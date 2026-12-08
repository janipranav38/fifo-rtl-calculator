# Timing constraint for calculator_main (Quartus Prime Timing Analyzer)
# A 10 ns (100 MHz) clock gave -3.335 ns setup slack.
# At 14 ns: setup slack +0.665 ns, hold slack +0.529 ns, Fmax 74.99 MHz.

create_clock -name clk -period 14.000 [get_ports {clk}]
derive_clock_uncertainty
