# ============================================================================
# run.do - QuestaSim execution script with APB & SPI Environments
# ============================================================================

quit -sim

vlib work
vmap work work

# ----------------------------------------------------------------------------
# 1. Compile the RTL Design WITH Code Coverage enabled (+cover)
# ----------------------------------------------------------------------------
vlog -work work -vopt -sv -stats=none +cover=bcestf apb_regfile.sv
vlog -work work -vopt -sv -stats=none +cover=bcestf spi_core.sv
vlog -work work -vopt -sv -stats=none +cover=bcestf spi_master.sv

# ----------------------------------------------------------------------------
# 2. Compile Interfaces
# ----------------------------------------------------------------------------
vlog -work work -vopt -sv -stats=none apb_if.sv
vlog -work work -vopt -sv -stats=none spi_if.sv

# ----------------------------------------------------------------------------
# 4. Compile RAL (Register Abstraction Layer)
# ----------------------------------------------------------------------------
vlog -work work -vopt -sv -stats=none spi_reg.sv
vlog -work work -vopt -sv -stats=none spi_reg_block.sv
vlog -work work -vopt -sv -stats=none spi_adapter.sv
vlog -work work -vopt -sv -stats=none spi_seq_pkg.sv

# ----------------------------------------------------------------------------
# 3. Compile UVM Base Packages & Sequence Items
# ----------------------------------------------------------------------------
vlog -work work -vopt -sv -stats=none apb_shared_pkg.sv
vlog -work work -vopt -sv -stats=none apb_config_obj_pkg.sv
vlog -work work -vopt -sv -stats=none apb_seq_item_pkg.sv
# Assuming you named these similarly based on standard UVM structure
vlog -work work -vopt -sv -stats=none spi_seq_item.sv



# ----------------------------------------------------------------------------
# 5. Compile APB Agent Components
# ----------------------------------------------------------------------------
vlog -work work -vopt -sv -stats=none apb_driver_pkg.sv
vlog -work work -vopt -sv -stats=none apb_monitor_pkg.sv
vlog -work work -vopt -sv -stats=none apb_sequencer_pkg.sv
vlog -work work -vopt -sv -stats=none apb_agent_pkg.sv

# ----------------------------------------------------------------------------
# 6. Compile SPI Agent Components (From Screenshot)
# ----------------------------------------------------------------------------
vlog -work work -vopt -sv -stats=none spi_sequencer.sv
vlog -work work -vopt -sv -stats=none spi_monitor.sv
vlog -work work -vopt -sv -stats=none spi_driver.sv
# vlog -work work -vopt -sv -stats=none spi_sequencer.sv (Uncomment if you have a separate sequencer file)
vlog -work work -vopt -sv -stats=none spi_agent.sv

# ----------------------------------------------------------------------------
# 7. Compile Environment Components
# ----------------------------------------------------------------------------
vlog -work work -vopt -sv -stats=none apb_scoreboard_pkg.sv
vlog -work work -vopt -sv -stats=none apb_coverage_collector_pkg.sv
vlog -work work -vopt -sv -stats=none spi_scoreboard.sv
vlog -work work -vopt -sv -stats=none spi_coverage_collector.sv
vlog -work work -vopt -sv -stats=none apb_env_pkg.sv

# ----------------------------------------------------------------------------
# 8. Compile Test & Top
# ----------------------------------------------------------------------------
vlog -work work -vopt -sv -stats=none apb_test_pkg.sv
vlog -work work -vopt -sv -stats=none tb_top.sv

# ----------------------------------------------------------------------------
# 9. Load Simulation with access (+acc), coverage (-cover), and HIGH verbosity
# ----------------------------------------------------------------------------
vsim -voptargs=+acc -cover work.tb_top +UVM_TESTNAME=sanity_test +UVM_VERBOSITY=UVM_HIGH

# Save the code coverage database automatically when simulation ends
coverage save SPI_Master_Cov.ucdb -onexit

# Initialize simulation at time 0 to build the UVM component hierarchy
run 0

# ============================================================================
# 10. Populate the Waveform Viewer
# ============================================================================

# --- Physical Interfaces ---
add wave -position insertpoint -divider "APB Physical Bus"
add wave -position insertpoint sim:/tb_top/apbif/*

add wave -position insertpoint -divider "SPI Physical Bus"
add wave -position insertpoint sim:/tb_top/spiif/*

# --- RTL Internal Hierarchy: Register File ---
add wave -position insertpoint -divider "DUT: RegFile - Config & Status"
add wave -position insertpoint -radix hexadecimal sim:/tb_top/u_dut/u_regfile/ctrl_word
add wave -position insertpoint -radix hexadecimal sim:/tb_top/u_dut/u_regfile/ss_ctrl_word
add wave -position insertpoint -radix hexadecimal sim:/tb_top/u_dut/u_regfile/clk_div_word
add wave -position insertpoint -radix hexadecimal sim:/tb_top/u_dut/u_regfile/delay_word

add wave -position insertpoint -radix binary sim:/tb_top/u_dut/u_regfile/status_word
add wave -position insertpoint -radix binary sim:/tb_top/u_dut/u_regfile/int_en_word
add wave -position insertpoint -radix binary sim:/tb_top/u_dut/u_regfile/int_stat_word

add wave -position insertpoint -divider "DUT: RegFile - FIFOs"
add wave -position insertpoint -radix hexadecimal sim:/tb_top/u_dut/u_regfile/tx_word
add wave -position insertpoint -radix hexadecimal sim:/tb_top/u_dut/u_regfile/rx_push_data

# --- RTL Internal Hierarchy: SPI Core ---
add wave -position insertpoint -divider "DUT: SPI Core Internals"
add wave -position insertpoint sim:/tb_top/u_dut/u_core/state
add wave -position insertpoint -radix hexadecimal sim:/tb_top/u_dut/u_core/sh_tx
add wave -position insertpoint -radix hexadecimal sim:/tb_top/u_dut/u_core/sh_rx
add wave -position insertpoint -radix unsigned sim:/tb_top/u_dut/u_core/bit_cnt
add wave -position insertpoint sim:/tb_top/u_dut/u_core/*

# ----------------------------------------------------------------------------
# 11. Execute the Test
# ----------------------------------------------------------------------------
run -all