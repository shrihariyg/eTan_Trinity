## =============================================================================
## picouC ATtiny204 Replica - Basys3 Constraints
## =============================================================================

set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]
## ATtiny204 Pin Mapping:
##   pa[0] = PA0 (GPIO / SPI_CS)             ? Pmod JC pin 1
##   pa[1] = PA1 (GPIO / SPI_MOSI / UART_TX) ? Pmod JC pin 2
##   pa[2] = PA2 (GPIO / SPI_MISO / UART_RX / TWI_SDA) ? Pmod JC pin 3
##   pa[3] = PA3 (GPIO / SPI_SCK  / TWI_SCL) ? Pmod JC pin 4
##   pa[4] = PA6 (UART_TX default / SPI_MOSI alt) ? Pmod JC pin 7
##   pa[5] = PA7 (UART_RX default / SPI_MISO alt) ? Pmod JC pin 8
##
##   sw_gpio[0] = GPIO Input  ? Slide Switch SW0
##   sw_gpio[1] = GPIO Input  ? Slide Switch SW1
##   led_boot   = Boot Status ? LD0
##
##   uart_tx_pin = USART0 TX to USB-UART ? UART TX (A18)
##   uart_rx_pin = USART0 RX from USB-UART (unused in top - UART RX driven from Pmod)
## =============================================================================

## ---- System Clock (100MHz onboard oscillator) ----
set_property PACKAGE_PIN W5 [get_ports clk]
set_property IOSTANDARD LVCMOS33 [get_ports clk]
create_clock -period 10.000 -name sys_clk_pin -waveform {0.000 5.000} -add [get_ports clk]

## ---- Reset (BTNC - center pushbutton) ----
set_property PACKAGE_PIN U18 [get_ports resetn]
set_property IOSTANDARD LVCMOS33 [get_ports resetn]

## ---- Boot LED (LD0 - leftmost) ----
set_property PACKAGE_PIN U16 [get_ports led_boot]
set_property IOSTANDARD LVCMOS33 [get_ports led_boot]

## ---- GPIO Slide Switches (duplicate input for PA pins) ----
set_property PACKAGE_PIN V17 [get_ports {sw_gpio[0]}]
set_property PACKAGE_PIN V16 [get_ports {sw_gpio[1]}]
set_property IOSTANDARD LVCMOS33 [get_ports {sw_gpio[*]}]

## =============================================================================
## ATtiny204 PA Pins ? Pmod JC (6-pin subset)
## Pmod JC is a standard 12-pin Pmod on the right side of the Basys3.
## Connector: JC1/JC2/JC3/JC4 (top row) and JC7/JC8/JC9/JC10 (bottom row)
## =============================================================================
## PA0 - SPI_CS / GPIO            ? JC Pin 1 (K17)
set_property PACKAGE_PIN K17 [get_ports {pa[0]}]
set_property IOSTANDARD LVCMOS33 [get_ports {pa[0]}]

## PA1 - SPI_MOSI / UART_TX(alt) / GPIO ? JC Pin 2 (M18)
set_property PACKAGE_PIN M18 [get_ports {pa[1]}]
set_property IOSTANDARD LVCMOS33 [get_ports {pa[1]}]

## PA2 - SPI_MISO / UART_RX(alt) / TWI_SDA / GPIO ? JC Pin 3 (N17)
set_property PACKAGE_PIN N17 [get_ports {pa[2]}]
set_property IOSTANDARD LVCMOS33 [get_ports {pa[2]}]
set_property PULLUP true [get_ports {pa[2]}]

## PA3 - SPI_SCK / TWI_SCL / GPIO ? JC Pin 4 (P18)
set_property PACKAGE_PIN P18 [get_ports {pa[3]}]
set_property IOSTANDARD LVCMOS33 [get_ports {pa[3]}]
set_property PULLUP true [get_ports {pa[3]}]

## PA6 - UART_TX(default) / SPI_MOSI(alt) / GPIO ? JC Pin 7 (L17)
set_property PACKAGE_PIN L17 [get_ports {pa[4]}]
set_property IOSTANDARD LVCMOS33 [get_ports {pa[4]}]

## PA7 - UART_RX(default) / SPI_MISO(alt) / GPIO ? JC Pin 8 (M19)
set_property PACKAGE_PIN M19 [get_ports {pa[5]}]
set_property IOSTANDARD LVCMOS33 [get_ports {pa[5]}]

## =============================================================================
## USB-UART Bridge (Basys3 onboard UART - always wired to USART0)
## This mirrors PA6/PA7 so you can use a PC terminal directly.
## =============================================================================
## UART TX to PC (A18 ? USB chip)
set_property PACKAGE_PIN A18 [get_ports uart_tx_pin]
set_property IOSTANDARD LVCMOS33 [get_ports uart_tx_pin]

## UART RX from PC (B18 ? USB chip)  [declared as uart_rx_pin in top, unused - driven from Pmod]
## If you want the PC keyboard to send to the CPU:
##   Bridge JC Pin 8 (PA7) to the Basys3 RX pin physically via a jumper wire,
##   OR route the uart_rx_pin directly in top.v by ORing both sources.
## For now it is declared so Vivado does not error on an unconnected input.
set_property PACKAGE_PIN B18 [get_ports uart_rx_pin]
set_property IOSTANDARD LVCMOS33 [get_ports uart_rx_pin]
