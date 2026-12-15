set cd_dma {cd32_top:cd32|akiko_chipdma:akiko_chipdma}
set_multicycle_path -from [get_registers "${cd_dma}|taken ${cd_dma}|sampled ${cd_dma}|wb_block"] -to [get_registers {sdram_ctrl:sdram|*}] -setup 2
set_multicycle_path -from [get_registers "${cd_dma}|taken ${cd_dma}|sampled ${cd_dma}|wb_block"] -to [get_registers {sdram_ctrl:sdram|*}] -hold 1
set_multicycle_path -from [get_registers "${cd_dma}|a_addr[*] ${cd_dma}|a_we ${cd_dma}|a_wbyte[*]"] -to [get_registers {sdram_ctrl:sdram|*}] -setup 2
set_multicycle_path -from [get_registers "${cd_dma}|a_addr[*] ${cd_dma}|a_we ${cd_dma}|a_wbyte[*]"] -to [get_registers {sdram_ctrl:sdram|*}] -hold 1

create_clock -name spi_ss3 -period 200.000 [get_ports {SPI_SS3}]
set_clock_groups -asynchronous -group [get_clocks {spi_ss3}]
