set pll_base pll|altpll_component|auto_generated|pll1

create_clock -name {CLOCK_27} -period 37.037 [get_ports {CLOCK_27}]
create_clock -name {SPI_SCK} -period 41.666 -waveform { 20.8 41.666 } [get_ports {SPI_SCK}]

derive_pll_clocks
derive_clock_uncertainty

# One PLL: clk[0] memories (114.55 MHz), clk[1] video (28.64), clk[2] core (14.32). They are
# related (edges aligned) and analysed together; the core crosses between them directly.
set clk_mem ${pll_base}|clk\[0\]

# SDRAM_CLK = clk_mem inverted, through an ALTDDIO_OUT
create_generated_clock -name sdram_clk -source [get_pins ${clk_mem}] -invert [get_ports SDRAM_CLK]

set_clock_groups -asynchronous \
	-group [get_clocks {SPI_SCK}] \
	-group [get_clocks [list ${pll_base}|clk\[0\] ${pll_base}|clk\[1\] ${pll_base}|clk\[2\] sdram_clk]]

# SPI host interface: driven on the falling edge of SPI_SCK, sampled on the rising one
set_input_delay -add_delay -clock_fall -clock [get_clocks {SPI_SCK}] 1.000 [get_ports {SPI_DI}]
set_input_delay -add_delay -clock_fall -clock [get_clocks {SPI_SCK}] 1.000 [get_ports {CONF_DATA0}]
set_input_delay -add_delay -clock_fall -clock [get_clocks {SPI_SCK}] 1.000 [get_ports {SPI_SS2}]
set_input_delay -add_delay -clock_fall -clock [get_clocks {SPI_SCK}] 1.000 [get_ports {SPI_SS3}]
set_output_delay -add_delay -clock_fall -clock [get_clocks {SPI_SCK}] 1.000 [get_ports {SPI_DO}]

# SDRAM reads: the data is taken in the I/O cell register on the first clk_mem edge after
# the SDRAM_CLK edge that launched it (as on MiSTer and the Calypso); placement cannot
# change it.
set_false_path -from [get_ports SDRAM_DQ[*]]

# the chip samples on the rising edge of SDRAM_CLK (tIS 1.5 ns, tIH 0.8 ns)
set_output_delay -clock sdram_clk -max 1.5 [get_ports {SDRAM_DQ[*] SDRAM_A[*] SDRAM_BA[*] SDRAM_n* SDRAM_DQM* SDRAM_CKE}]
set_output_delay -clock sdram_clk -min -0.8 [get_ports {SDRAM_DQ[*] SDRAM_A[*] SDRAM_BA[*] SDRAM_n* SDRAM_DQM* SDRAM_CKE}]

set_false_path -to [get_ports {VGA_*}]
set_false_path -to [get_ports {LED}]
set_false_path -to [get_ports {AUDIO_L}]
set_false_path -to [get_ports {AUDIO_R}]
