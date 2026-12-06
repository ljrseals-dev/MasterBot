# Demo timing constraints only.
# This is a placeholder clock target, not a validated board or process constraint.
create_clock -name clk -period 4.000 [get_ports clk]
set_clock_uncertainty 0.100 [get_clocks clk]
set_input_delay  1.500 -clock clk [remove_from_collection [all_inputs] [get_ports clk]]
set_output_delay 1.500 -clock clk [all_outputs]
set_false_path -from [get_ports rst_n]
