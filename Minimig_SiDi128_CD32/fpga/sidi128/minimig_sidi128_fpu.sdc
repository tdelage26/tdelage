set fpu_eng  {TG68K:tg68k|tg68k_fpu:\genfpu:fpu|tg68k_fpu_engine:engine}
set fpu_port {TG68K:tg68k|tg68k_fpu:\genfpu:fpu|fpu_port:port}
set fpu_kern {TG68K:tg68k|TG68KdotC_Kernel:pf68K_Kernel_inst}

set fpu_bus [get_registers "${fpu_eng}|bus_addr*"]
set fpu_bus [add_to_collection $fpu_bus [get_registers "${fpu_eng}|bus_state*"]]
set fpu_bus [add_to_collection $fpu_bus [get_registers "${fpu_eng}|st*"]]
set fpu_bus [add_to_collection $fpu_bus [get_registers "${fpu_eng}|done"]]
set fpu_rest [remove_from_collection [get_registers "${fpu_eng}|*"] $fpu_bus]

set_multicycle_path -from $fpu_rest -setup 4
set_multicycle_path -from $fpu_rest -hold 3
set_multicycle_path -from $fpu_bus -setup 3
set_multicycle_path -from $fpu_bus -hold 2
set_multicycle_path -from $fpu_bus -to [get_registers "${fpu_kern}|*"] -setup 4
set_multicycle_path -from $fpu_bus -to [get_registers "${fpu_kern}|*"] -hold 3

set_multicycle_path -from [get_registers "${fpu_eng}|*"] -to [get_registers "${fpu_port}|*"] -setup 1
set_multicycle_path -from [get_registers "${fpu_eng}|*"] -to [get_registers "${fpu_port}|*"] -hold 0

set fpu_hq [add_to_collection [get_registers "${fpu_kern}|cp_hq"] [get_registers "${fpu_kern}|cp_gq"]]
set fpu_outside [remove_from_collection [all_registers] [get_registers "${fpu_kern}|*"]]
set_multicycle_path -from $fpu_hq -to $fpu_outside -setup 3
set_multicycle_path -from $fpu_hq -to $fpu_outside -hold 2

if { [string equal "quartus_fit" $::TimeQuestInfo(nameofexecutable)] } {
    set_max_delay -from [get_registers {TG68K:tg68k|datatg68[*]}] -to [get_registers "${fpu_kern}|*"] 8.4
    set_max_delay -from [get_registers {TG68K:tg68k|block_turbo TG68K:tg68k|clkena_term_r TG68K:tg68k|clkena_gate_r}] \
                  -to [get_registers {TG68K:tg68k|clkena_term_r}] 8.4
    set_max_delay -from [get_keepers {sdram_ctrl:sdram*|sdram_state*}] -to [get_keepers {sdram_ctrl:sdram*|sd_cmd[*]}] 8.4
}
