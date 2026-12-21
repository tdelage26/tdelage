create_clock -name {CLOCK_27} -period 37.037 [get_ports {CLOCK_27}]
create_clock -name {SPI_SCK}  -period 41.666 [get_ports {SPI_SCK}]

derive_pll_clocks
derive_clock_uncertainty

set PLL       {emu|pll|pll_inst|altpll_component|auto_generated|pll1}
set PLL_AUDIO {pll_audio|altpll_component|auto_generated|pll1}
set clk_sys     "${PLL}|clk[0]"
set clk_ram     "${PLL}|clk[1]"
set clk_ram_pin "${PLL}|clk[2]"
set clk_audio   "${PLL_AUDIO}|clk[0]"

create_generated_clock -name {sdram_clk_pin} -invert \
    -source [get_pins $clk_ram_pin] [get_ports {SDRAM_CLK}]

set sdram_out_ports [get_ports {SDRAM_CKE SDRAM_A[*] SDRAM_BA[*] SDRAM_DQML SDRAM_DQMH SDRAM_nCS SDRAM_nCAS SDRAM_nRAS SDRAM_nWE SDRAM_DQ[*]}]

set_output_delay -clock {sdram_clk_pin} -max  1.500 $sdram_out_ports
set_output_delay -clock {sdram_clk_pin} -min -0.800 $sdram_out_ports

set_input_delay -clock {sdram_clk_pin} -max 6.000 [get_ports {SDRAM_DQ[*]}]
set_input_delay -clock {sdram_clk_pin} -min 2.500 [get_ports {SDRAM_DQ[*]}]

set dq_capture_regs [get_registers {*sdram:u_core|dq_fall_q[*]}]
if {[get_collection_size $dq_capture_regs] != 16} {
    post_message -type error "VirtualBoy_sidi128.sdc: expected 16 SDRAM DQ capture registers, found [get_collection_size $dq_capture_regs]"
} else {
    set_multicycle_path -setup -end 2 -from [get_ports {SDRAM_DQ[*]}] -to $dq_capture_regs
}

set_clock_groups -asynchronous \
    -group [get_clocks {CLOCK_27}] \
    -group [get_clocks {SPI_SCK}] \
    -group [get_clocks [list $clk_sys $clk_ram $clk_ram_pin sdram_clk_pin]] \
    -group [get_clocks [list $clk_audio]]

set cpu_ce_regs [get_registers -nowarn {*|NECv810:u_cpu|*}]
set cpu_fast_regs [get_registers -nowarn {
    *|NECv810:u_cpu|necv810_regfile:u_gpr|*
    *|NECv810:u_cpu|necv810_integer_engine:u_int|addend_q*
    *|NECv810:u_cpu|necv810_integer_engine:u_int|multiplicand3_q*
    *|NECv810:u_cpu|necv810_bus_engine:u_bus|ready_s_q*
    *|NECv810:u_cpu|necv810_bus_engine:u_bus|szrq_s_q*
    *|NECv810:u_cpu|necv810_bus_engine:u_bus|hldrq_s_q*
    *|NECv810:u_cpu|hold_data_q*
    *|NECv810:u_cpu|necv810_bus_engine:u_bus|early_*
    *|NECv810:u_cpu|trace_valid_o*
    *|NECv810:u_cpu|*altsyncram*
}]
set cpu_ce_regs [remove_from_collection $cpu_ce_regs $cpu_fast_regs]

if {[get_collection_size $cpu_ce_regs] == 0} {
    post_message -type error "VirtualBoy_sidi128.sdc: no CPU clock-enable registers matched"
} else {
    post_message -type info "CPU clock-enable multicycle: [get_collection_size $cpu_ce_regs] registers, [get_collection_size $cpu_fast_regs] left at one period"
    set_multicycle_path -setup 2 -from $cpu_ce_regs -to $cpu_ce_regs
    set_multicycle_path -hold  1 -from $cpu_ce_regs -to $cpu_ce_regs
}

set_false_path -to   [get_ports {VGA_*}]
set_false_path -to   [get_ports {HDMI_R[*] HDMI_G[*] HDMI_B[*] HDMI_HS HDMI_VS HDMI_DE HDMI_PCLK}]
set_false_path -to   [get_ports {HDMI_SDA HDMI_SCL HDMI_RST HDMI_MCLK HDMI_BCK HDMI_LRCK HDMI_SDATA}]
set_false_path -from [get_ports {HDMI_SDA HDMI_SCL HDMI_INT}]
set_false_path -to   [get_ports {I2S_BCK I2S_LRCK I2S_DATA}]
set_false_path -to   [get_ports {AUDIO_L AUDIO_R}]
set_false_path -to   [get_ports {LED}]
set_false_path -from [get_ports {SPI_* CONF_DATA0}]
set_false_path -to   [get_ports {SPI_DO}]
