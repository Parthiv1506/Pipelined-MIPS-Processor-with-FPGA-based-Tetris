## Basys3 constraints for top.v
## Verified against Digilent's official Basys-3-Master.xdc

## Clock (100MHz onboard oscillator)
set_property -dict { PACKAGE_PIN W5  IOSTANDARD LVCMOS33 } [get_ports clk]
create_clock -add -name sys_clk_pin -period 10.00 -waveform {0 5} [get_ports clk]

## Buttons (game controls + reset)
set_property -dict { PACKAGE_PIN U18 IOSTANDARD LVCMOS33 } [get_ports btnC]  ;# reset
set_property -dict { PACKAGE_PIN T18 IOSTANDARD LVCMOS33 } [get_ports btnU]  ;# BTN_ROTATE
set_property -dict { PACKAGE_PIN W19 IOSTANDARD LVCMOS33 } [get_ports btnL]  ;# BTN_LEFT
set_property -dict { PACKAGE_PIN T17 IOSTANDARD LVCMOS33 } [get_ports btnR]  ;# BTN_RIGHT
set_property -dict { PACKAGE_PIN U17 IOSTANDARD LVCMOS33 } [get_ports btnD]  ;# BTN_DROP

## LCD, on Pmod JB. Wire the matching JHD204A pin (in parens) to each.
set_property -dict { PACKAGE_PIN A14 IOSTANDARD LVCMOS33 } [get_ports lcd_rs]     ;# JB1  -> LCD pin 4  (RS)
set_property -dict { PACKAGE_PIN A16 IOSTANDARD LVCMOS33 } [get_ports lcd_e]      ;# JB2  -> LCD pin 6  (E)
set_property -dict { PACKAGE_PIN B15 IOSTANDARD LVCMOS33 } [get_ports {lcd_db[0]}] ;# JB3 -> LCD pin 11 (DB4)
set_property -dict { PACKAGE_PIN B16 IOSTANDARD LVCMOS33 } [get_ports {lcd_db[1]}] ;# JB4 -> LCD pin 12 (DB5)
set_property -dict { PACKAGE_PIN A15 IOSTANDARD LVCMOS33 } [get_ports {lcd_db[2]}] ;# JB7 -> LCD pin 13 (DB6)
set_property -dict { PACKAGE_PIN A17 IOSTANDARD LVCMOS33 } [get_ports {lcd_db[3]}] ;# JB8 -> LCD pin 14 (DB7)
## JB5/JB11 = GND on the Pmod header - use one of these to tie the LCD's
## VSS (pin 1) to the Basys3's ground, so both boards share a reference
## even though the LCD's VDD/backlight power comes from a separate 5V
## supply (see the power note below).
## JB6/JB12 = 3.3V - not used; the LCD needs 5V, supplied externally.

## VGA, on the Basys3's dedicated on-board VGA connector - no external
## wiring needed, just a VGA cable to a monitor. Pins verified against
## Digilent's official Basys3_Master.xdc.
set_property -dict { PACKAGE_PIN P19 IOSTANDARD LVCMOS33 } [get_ports vga_hsync]
set_property -dict { PACKAGE_PIN R19 IOSTANDARD LVCMOS33 } [get_ports vga_vsync]
set_property -dict { PACKAGE_PIN G19 IOSTANDARD LVCMOS33 } [get_ports {vga_red[0]}]
set_property -dict { PACKAGE_PIN H19 IOSTANDARD LVCMOS33 } [get_ports {vga_red[1]}]
set_property -dict { PACKAGE_PIN J19 IOSTANDARD LVCMOS33 } [get_ports {vga_red[2]}]
set_property -dict { PACKAGE_PIN N19 IOSTANDARD LVCMOS33 } [get_ports {vga_red[3]}]
set_property -dict { PACKAGE_PIN J17 IOSTANDARD LVCMOS33 } [get_ports {vga_green[0]}]
set_property -dict { PACKAGE_PIN H17 IOSTANDARD LVCMOS33 } [get_ports {vga_green[1]}]
set_property -dict { PACKAGE_PIN G17 IOSTANDARD LVCMOS33 } [get_ports {vga_green[2]}]
set_property -dict { PACKAGE_PIN D17 IOSTANDARD LVCMOS33 } [get_ports {vga_green[3]}]
set_property -dict { PACKAGE_PIN N18 IOSTANDARD LVCMOS33 } [get_ports {vga_blue[0]}]
set_property -dict { PACKAGE_PIN L18 IOSTANDARD LVCMOS33 } [get_ports {vga_blue[1]}]
set_property -dict { PACKAGE_PIN K18 IOSTANDARD LVCMOS33 } [get_ports {vga_blue[2]}]
set_property -dict { PACKAGE_PIN J18 IOSTANDARD LVCMOS33 } [get_ports {vga_blue[3]}]

## Configuration options
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property CFGBVS VCCO [current_design]
set_property BITSTREAM.GENERAL.COMPRESS TRUE [current_design]
set_property BITSTREAM.CONFIG.CONFIGRATE 33 [current_design]
set_property CONFIG_MODE SPIx4 [current_design]
