create_clock -name CLOCK_50 -period 20.000 [get_ports CLOCK_50]
create_generated_clock -name clk25 -source [get_ports CLOCK_50] -divide_by 2 [get_pins {game_system:system_i|clk_div2:u_div|clk_out|q}]
derive_clock_uncertainty
set_false_path -from [get_ports {KEY[*] SW[*] SW17}] -to [get_registers {*|key_meta}]
# Internal path budgets only, not a board delay model.
set_max_delay 14.000 -to [get_ports {VGA_* LEDG[*]}]
set_min_delay 0.000 -to [get_ports {VGA_* LEDG[*]}]

