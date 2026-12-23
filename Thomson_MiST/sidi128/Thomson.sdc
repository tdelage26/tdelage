set_time_format -unit ns -decimal_places 3

derive_pll_clocks -create_base_clocks
derive_clock_uncertainty

create_clock -name {SPI_SCK} -period 41.666 -waveform { 20.8 41.666 } [get_ports {SPI_SCK}]
create_clock -name {QSCK} -period 41.666 -waveform { 20.8 41.666 } [get_ports {QSCK}]

set sys_clk   "pll|altpll_component|auto_generated|pll1|clk[0]"
set sdram_clk "pll|altpll_component|auto_generated|pll1|clk[1]"

set_clock_groups -asynchronous -group [get_clocks {SPI_SCK}] -group [get_clocks {QSCK}] -group [get_clocks {pll|altpll_component|auto_generated|pll1|clk[*]}]

set_input_delay  -clock_fall -clock [get_clocks {SPI_SCK}] 1.000 [get_ports {CONF_DATA0 SPI_DI SPI_SS2 SPI_SS3}]
set_output_delay -clock_fall -clock [get_clocks {SPI_SCK}] 1.000 [get_ports {SPI_DO}]
set_input_delay  -clock_fall -clock [get_clocks {QSCK}] 1.000 [get_ports {QCSn QDAT[*]}]

set_input_delay  -clock [get_clocks $sdram_clk] -reference_pin [get_ports {SDRAM_CLK}] -max 6.4 [get_ports {SDRAM_DQ[*]}]
set_input_delay  -clock [get_clocks $sdram_clk] -reference_pin [get_ports {SDRAM_CLK}] -min 3.2 [get_ports {SDRAM_DQ[*]}]
set_output_delay -clock [get_clocks $sdram_clk] -reference_pin [get_ports {SDRAM_CLK}] -max 1.5 [get_ports {SDRAM_D* SDRAM_A* SDRAM_BA* SDRAM_n* SDRAM_CKE}]
set_output_delay -clock [get_clocks $sdram_clk] -reference_pin [get_ports {SDRAM_CLK}] -min -0.8 [get_ports {SDRAM_D* SDRAM_A* SDRAM_BA* SDRAM_n* SDRAM_CKE}]

set_multicycle_path -from [get_clocks $sdram_clk] -to [get_clocks $sys_clk] -setup 2

set_output_delay -clock [get_clocks $sys_clk] 1.000 [get_ports {VGA_*}]
set_multicycle_path -to [get_ports {VGA_*}] -setup 2
set_multicycle_path -to [get_ports {VGA_*}] -hold 1

set_false_path -to [get_ports {LED AUDIO_L AUDIO_R UART_TX}]
set_false_path -from [get_ports {UART_RX}]
set_false_path -to [get_ports {I2S_* SPDIF HDMI_BCK HDMI_LRCK HDMI_SDATA HDMI_MCLK HDMI_RST HDMI_SCL HDMI_SDA}]
set_false_path -from [get_ports {HDMI_SCL HDMI_SDA HDMI_INT}]

set cpu1 [remove_from_collection [get_registers {*|mc6809:i_cpu|*}] [get_registers {*|mc6809:i_cpu|reset_* *|mc6809:i_cpu|nmi_* *|mc6809:i_cpu|emu_inst*}]]
set_multicycle_path -from $cpu1 -setup 3
set_multicycle_path -from $cpu1 -hold 2
set_multicycle_path -from [get_registers {*|cpu_drq* *|cpu1_irq *|cpu1_firq}] -to [get_registers {*|mc6809:i_cpu|*}] -setup 3
set_multicycle_path -from [get_registers {*|cpu_drq* *|cpu1_irq *|cpu1_firq}] -to [get_registers {*|mc6809:i_cpu|*}] -hold 2

set_multicycle_path -from [get_registers {*|mc6809is:i_cpv|*}] -setup 3
set_multicycle_path -from [get_registers {*|mc6809is:i_cpv|*}] -hold 2
set_multicycle_path -from [get_registers {*|cpu_drq*}] -to [get_registers {*|mc6809is:i_cpv|*}] -setup 3
set_multicycle_path -from [get_registers {*|cpu_drq*}] -to [get_registers {*|mc6809is:i_cpv|*}] -hold 2

set_multicycle_path -from [get_registers {*|mc6805_cpu:*|*}] -setup 3
set_multicycle_path -from [get_registers {*|mc6805_cpu:*|*}] -hold 2
set_multicycle_path -from [get_registers {*|mc6805_mcu:*|dr_q*}] -to [get_registers {*|mc6805_cpu:*|*}] -setup 3
set_multicycle_path -from [get_registers {*|mc6805_mcu:*|dr_q*}] -to [get_registers {*|mc6805_cpu:*|*}] -hold 2

set_multicycle_path -from [get_registers {*|video:i_video|hcpt* *|video:i_video|vcpt*}] -to [get_registers {*|video:i_video|ovl0* *|video:i_video|ovr0* *|video:i_video|ovg0* *|video:i_video|ovb0*}] -setup 2
set_multicycle_path -from [get_registers {*|video:i_video|hcpt* *|video:i_video|vcpt*}] -to [get_registers {*|video:i_video|ovl0* *|video:i_video|ovr0* *|video:i_video|ovg0* *|video:i_video|ovb0*}] -hold 1
