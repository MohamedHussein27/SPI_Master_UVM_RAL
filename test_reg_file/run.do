# ============================================================================
# run.do - Dynamic QuestaSim execution script 
# Usage: do run.do  
# Example: do run.do spi_slave_loopback_test random
# ============================================================================

quit -sim

vlib work
vmap work work

# ----------------------------------------------------------------------------
# 1-8. Compile RTL, Interfaces, UVM, and VIP Components
# ----------------------------------------------------------------------------
vlog -work work -vopt -sv -stats=none +cover=bcestf apb_regfile.sv
vlog -work work -vopt -sv -stats=none +cover=bcestf spi_core.sv
vlog -work work -vopt -sv -stats=none +cover=bcestf spi_master.sv

vlog -work work -vopt -sv -stats=none apb_if.sv
vlog -work work -vopt -sv -stats=none spi_if.sv

vlog -work work -vopt -sv -stats=none spi_reg.sv
vlog -work work -vopt -sv -stats=none spi_reg_block.sv
vlog -work work -vopt -sv -stats=none spi_adapter.sv
vlog -work work -vopt -sv -stats=none spi_seq_pkg.sv

vlog -work work -vopt -sv -stats=none apb_shared_pkg.sv
vlog -work work -vopt -sv -stats=none apb_config_obj_pkg.sv
vlog -work work -vopt -sv -stats=none apb_seq_item_pkg.sv
vlog -work work -vopt -sv -stats=none spi_seq_item.sv

vlog -work work -vopt -sv -stats=none apb_driver_pkg.sv
vlog -work work -vopt -sv -stats=none apb_monitor_pkg.sv
vlog -work work -vopt -sv -stats=none apb_sequencer_pkg.sv
vlog -work work -vopt -sv -stats=none apb_agent_pkg.sv

vlog -work work -vopt -sv -stats=none spi_sequencer.sv
vlog -work work -vopt -sv -stats=none spi_monitor.sv
vlog -work work -vopt -sv -stats=none spi_driver.sv
vlog -work work -vopt -sv -stats=none spi_agent.sv

vlog -work work -vopt -sv -stats=none spi_virtual_sequencer.sv
vlog -work work -vopt -sv -stats=none apb_scoreboard_pkg.sv
vlog -work work -vopt -sv -stats=none apb_coverage_collector_pkg.sv
vlog -work work -vopt -sv -stats=none spi_scoreboard.sv
vlog -work work -vopt -sv -stats=none spi_coverage_collector.sv
vlog -work work -vopt -sv -stats=none apb_env_pkg.sv
vlog -work work -vopt -sv -stats=none spi_slave_seq_pkg.sv

vlog -work work -vopt -sv -stats=none apb_test_pkg.sv
vlog -work work -vopt -sv -stats=none tb_top.sv

# ----------------------------------------------------------------------------
# 9. Handle Dynamic Arguments for Test Name and Seed
# ----------------------------------------------------------------------------
if {[info exists 1]} {
    set TESTNAME $1
} else {
    set TESTNAME "sanity_test"
}

if {[info exists 2]} {
    set SEED $2
} else {
    set SEED "random"
}

echo "======================================================="
echo " RUNNING TEST: $TESTNAME "
echo " SEED: $SEED "
echo "======================================================="

# Load Simulation with dynamic test name and seed (Corrected variable syntax)
vsim -voptargs=+acc -cover -sv_seed $SEED work.tb_top +UVM_TESTNAME=$TESTNAME +UVM_VERBOSITY=UVM_HIGH

# Save the code coverage database automatically when simulation ends
coverage save SPI_Master_Cov.ucdb -onexit

# Initialize simulation at time 0 to build the UVM component hierarchy
run 0

# ----------------------------------------------------------------------------
# 10. Load Waveforms from external file
# ----------------------------------------------------------------------------
do wave.do

# ----------------------------------------------------------------------------
# 11. Execute the Test
# ----------------------------------------------------------------------------
run -all