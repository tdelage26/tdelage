set cyc_inst {TG68K:tg68k|cpu_cycles:\gen_ce020:cycles}
set_multicycle_path -from [get_registers "${cyc_inst}|*"]  -to [get_registers "${cyc_inst}|*"] -setup 4
set_multicycle_path -from [get_registers "${cyc_inst}|*"]  -to [get_registers "${cyc_inst}|*"] -hold 3
set_multicycle_path -from [get_registers {TG68K:tg68k|cyc_s_*}] -to [get_registers "${cyc_inst}|*"] -setup 4
set_multicycle_path -from [get_registers {TG68K:tg68k|cyc_s_*}] -to [get_registers "${cyc_inst}|*"] -hold 3
set_multicycle_path -from [get_keepers "${cyc_inst}|*altsyncram*"] -to [get_registers "${cyc_inst}|*"] -setup 4
set_multicycle_path -from [get_keepers "${cyc_inst}|*altsyncram*"] -to [get_registers "${cyc_inst}|*"] -hold 3

set_false_path -to [get_registers {fx_req_sync[0]}]
set_false_path -to [get_registers {fx_ack_sync[0]}]

set_false_path -from [get_registers {TG68K:tg68k|*}] -to [get_registers {fx68k:fx68k|*}]
set_false_path -from [get_registers {fx68k:fx68k|*}] -to [get_registers {TG68K:tg68k|*}]

set_multicycle_path -from [get_registers {TG68K:tg68k|data_write[*] TG68K:tg68k|data_write2[*]}] \
    -to [get_clocks {amiga_clk|amiga_clk_i|altpll_component|auto_generated|pll1|clk[2]}] -setup -end 2
set_multicycle_path -from [get_registers {TG68K:tg68k|data_write[*] TG68K:tg68k|data_write2[*]}] \
    -to [get_clocks {amiga_clk|amiga_clk_i|altpll_component|auto_generated|pll1|clk[2]}] -hold -end 1

if { [string equal "quartus_fit" $::TimeQuestInfo(nameofexecutable)] } {
    set_max_delay -from [get_keepers {sdram_ctrl:sdram*|cpu_cache_new:cache|dpram_256x32:*tram|*}] 8.4
    set_max_delay -from [get_keepers {sdram_ctrl:sdram*|cpu_cache_new:cache|dpram_be_1024x32:*|*}] 8.4
    set_max_delay -from [get_keepers {sdram_ctrl:sdram*|slot1_*}] -to [get_keepers {sdram_ctrl:sdram*|sd_cmd[*]}] 8.4
    set_max_delay -from [get_keepers {TG68K:tg68k|altsyncram:ic_tag_rtl_0|*}] 8.4
}
