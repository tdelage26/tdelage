set_time_format -unit ns -decimal_places 3

create_clock -name {clk_27} -period 37.037 -waveform { 0.000 18.518 } [get_ports {CLOCK_27}]
create_clock -name {SPI_SCK} -period 41.666 -waveform { 20.8 41.666 } [get_ports {SPI_SCK}]

derive_pll_clocks
derive_clock_uncertainty

set clk_sys  "pll|altpll_component|auto_generated|pll1|clk[0]"
set clk_mem  "pll|altpll_component|auto_generated|pll1|clk[1]"
set clk_sdc  "pll|altpll_component|auto_generated|pll1|clk[2]"
set clk_capa "pll|altpll_component|auto_generated|pll1|clk[3]"
set clk_capb "pll|altpll_component|auto_generated|pll1|clk[4]"
set clk_vga2 "pll_vga|altpll_component|auto_generated|pll1|clk[0]"
set clk_vga  "pll_vga|altpll_component|auto_generated|pll1|clk[1]"

set_clock_groups -asynchronous \
  -group [get_clocks {SPI_SCK}] \
  -group [get_clocks {clk_27}] \
  -group [get_clocks [list $clk_sys $clk_mem $clk_sdc $clk_capa $clk_capb]] \
  -group [get_clocks [list $clk_vga2 $clk_vga]]

set_multicycle_path -setup -end 2 -from [get_clocks $clk_sys] -to [get_keepers {se30_sdram:sdram|xs_*}]
set_multicycle_path -hold  -end 1 -from [get_clocks $clk_sys] -to [get_keepers {se30_sdram:sdram|xs_*}]
set_multicycle_path -setup -end 3 -from [get_clocks $clk_sys] -to [get_keepers {se30_sdram:sdram|a_wdata[*]}]
set_multicycle_path -hold  -end 2 -from [get_clocks $clk_sys] -to [get_keepers {se30_sdram:sdram|a_wdata[*]}]

create_generated_clock -name sdram_clk -invert -source [get_pins $clk_sdc] [get_ports {SDRAM_CLK}]

set_input_delay  -clock sdram_clk -max 6.5 [get_ports {SDRAM_DQ[*]}]
set_input_delay  -clock sdram_clk -min 2.5 [get_ports {SDRAM_DQ[*]}]

set_false_path -from [get_clocks {sdram_clk}] -to [get_keepers {se30_sdram:sdram|dq_qa[*] se30_sdram:sdram|dq_qb[*]}]

set SDRAM_OUT [get_ports {SDRAM_A[*] SDRAM_BA[*] SDRAM_DQ[*] SDRAM_DQMH SDRAM_DQML SDRAM_nCAS SDRAM_nRAS SDRAM_nWE SDRAM_nCS SDRAM_CKE}]
set_output_delay -clock sdram_clk -max  2.0 $SDRAM_OUT
set_output_delay -clock sdram_clk -min -0.8 $SDRAM_OUT

set k_all   [get_keepers {se30_machine:machine|tg68k:cpu|TG68KdotC_Kernel:kernel|*}]
set k_pmmu  [get_keepers {se30_machine:machine|tg68k:cpu|TG68KdotC_Kernel:kernel|TG68K_PMMU_030:*|*}]
set k_gated [remove_from_collection $k_all $k_pmmu]
set_multicycle_path -setup -end 2 -from $k_gated -to $k_gated
set_multicycle_path -hold  -end 1 -from $k_gated -to $k_gated

set fpu_apu  [get_keepers {*|se30_fpu_apu:apu|*}]
set fpu_p0   [get_keepers {*|se30_fpu_apu:apu|altsyncram:urom_rtl_0|* *|se30_fpu_apu:apu|altsyncram:entry_rtl_0|* *|se30_fpu_apu:apu|ua[*] *|se30_fpu_apu:apu|abort_l}]
set fpu_apu1 [remove_from_collection $fpu_apu $fpu_p0]
set_multicycle_path -setup -end 2 -from $fpu_apu1 -to $fpu_apu1
set_multicycle_path -hold  -end 1 -from $fpu_apu1 -to $fpu_apu1

set_false_path -to   [get_ports {VGA_*}]
set_false_path -to   [get_ports {AUDIO_L AUDIO_R LED UART_TX UART_RTS SPDIF I2S_* HDMI_BCK HDMI_LRCK HDMI_SDATA HDMI_MCLK}]
set_false_path -from [get_ports {UART_RX UART_CTS}]
set_false_path -to   [get_ports {HDMI_SCL HDMI_SDA HDMI_RST}]
set_false_path -from [get_ports {HDMI_SCL HDMI_SDA HDMI_INT}]
set_false_path -from [get_ports {CONF_DATA0 SPI_DI SPI_SS2 SPI_SS3}]
set_false_path -to   [get_ports {SPI_DO}]
