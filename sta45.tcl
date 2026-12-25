read_liberty ng.lib
read_verilog mapped.v
link_design core
create_clock -name cpu -period [expr {1000.0/$::env(MHZ)}] [get_ports clk]
set io [get_ports {reset ins[*] data[*]}]
puts "input count [llength $io]"
set_input_delay -clock cpu 0.2 $io
set_output_delay -clock cpu 0.2 [all_outputs]
set_input_transition 0.05 $io
set_clock_transition 0.05 [get_clocks cpu]
set_load 5 [all_outputs]
set_clock_uncertainty -setup 0.1 [get_clocks cpu]
check_setup
report_checks -digits 5 -fields {slew capacitance}
report_worst_slack -digits 6
report_checks -path_delay min -format end -digits 6
report_check_types -max_transition -all_violators
set_power_activity -input_ports [get_ports reset] -activity 0 -duty 0
source activity.tcl
report_power -digits 6
exit
