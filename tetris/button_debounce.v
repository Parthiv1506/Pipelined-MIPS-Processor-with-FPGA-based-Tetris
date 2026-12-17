`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////
// button_debounce: per-bit debounce for mechanical push buttons.
//
// input_sync.v (used downstream inside mem_io) only solves metastability -
// it says nothing about contact bounce, where a single physical press/
// release produces many rapid true transitions over a few milliseconds as
// the mechanical contacts settle. Without this module, top.v's buttons_raw
// would feed those bounces straight into the game, so one press of btnL
// could register as several BTN_LEFT events.
//
// Method: 2-flop synchronize each raw input, then sample it once per
// SAMPLE_MS into a small per-bit shift register (STABLE_SAMPLES deep). The
// debounced output only moves to a new level once every sample in that
// bit's shift register agrees - i.e. the input must have been quiet at the
// synchronized level for STABLE_SAMPLES consecutive samples before it's
// trusted. Total worst-case reaction latency is SAMPLE_MS * STABLE_SAMPLES;
// defaults below give 1ms * 15 = 15ms, comfortably inside the usual 5-20ms
// range tactile switches need to fully settle.
//////////////////////////////////////////////////////////////////////////////

module button_debounce #(
    parameter WIDTH          = 8,
    parameter CLK_FREQ_HZ    = 100_000_000,
    parameter SAMPLE_MS      = 1,
    parameter STABLE_SAMPLES = 15
)(
    input clk, rst,
    input      [WIDTH-1:0] raw,
    output reg [WIDTH-1:0] debounced
    );

    // ---- sample tick generator (one pulse every SAMPLE_MS) ----
    localparam TICK_DIV = (CLK_FREQ_HZ / 1000) * SAMPLE_MS - 1;
    reg [31:0] div_cnt;
    reg        tick;
    always @(posedge clk) begin
        if (rst) begin
            div_cnt <= 0;
            tick    <= 0;
        end else if (div_cnt == TICK_DIV) begin
            div_cnt <= 0;
            tick    <= 1;
        end else begin
            div_cnt <= div_cnt + 1;
            tick    <= 0;
        end
    end

    // ---- 2-flop metastability sync on the raw pins ----
    reg [WIDTH-1:0] sync_stage1, sync_stage2;
    always @(posedge clk) begin
        if (rst) begin
            sync_stage1 <= {WIDTH{1'b0}};
            sync_stage2 <= {WIDTH{1'b0}};
        end else begin
            sync_stage1 <= raw;
            sync_stage2 <= sync_stage1;
        end
    end

    // ---- per-bit "stable for STABLE_SAMPLES consecutive samples" shift ----
    genvar i;
    generate
        for (i = 0; i < WIDTH; i = i + 1) begin : DEBOUNCE_BIT
            reg [STABLE_SAMPLES-1:0] history;

            always @(posedge clk) begin
                if (rst) begin
                    history      <= {STABLE_SAMPLES{1'b0}};
                    debounced[i] <= 1'b0;
                end else if (tick) begin
                    history <= {history[STABLE_SAMPLES-2:0], sync_stage2[i]};

                    if (&history)
                        debounced[i] <= 1'b1;   // stable high for the full window
                    else if (~|history)
                        debounced[i] <= 1'b0;   // stable low for the full window
                    // else: mid-transition, hold the last debounced value
                end
            end
        end
    endgenerate

endmodule
