# QuestaSim / ModelSim run script
# Run from the repository root:
#   GUI:   vsim -do sim/run.do
#   Batch: vsim -c -do sim/run.do

vlib work
vlog -sv rtl/alu.sv rtl/register.sv rtl/top.sv tb/tb_calculator.sv
vsim -voptargs=+acc work.tb_calculator

if {![batch_mode]} {
    add wave *
}

run -all

if {[batch_mode]} {
    quit -f
}
