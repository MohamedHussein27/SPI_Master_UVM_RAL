// =============================================================================
// spi_reg_block_pkg.sv  —  uvm_reg_block for spi_master
//
// This is the RAL model.  It:
//   1. Instantiates all 9 register objects
//   2. Creates one APB map at base address 0x00, 4-byte bus width
//   3. Adds every register at its spec-defined byte offset
//   4. Locks the model (no more structural changes after build)
//
// The map has NO sequencer and NO adapter set here.
// Those are set in the environment's connect_phase, because the adapter
// needs to exist and the sequencer is inside the agent — neither belongs
// in the reg_block itself.
// =============================================================================
package spi_reg_block_pkg;
    import uvm_pkg::*;
    import spi_regs_pkg::*;
    `include "uvm_macros.svh"
 
    class spi_reg_block extends uvm_reg_block;
        `uvm_object_utils(spi_reg_block)
 
        // ── Register handles (one per spec §3 entry) ──────────────────────
        rand spi_ctrl_reg     CTRL;
             spi_status_reg   STATUS;    // RO — no rand
             spi_tx_data_reg  TX_DATA;   // WO — rand but FIFO push port
             spi_rx_data_reg  RX_DATA;   // RO — no rand
        rand spi_clk_div_reg  CLK_DIV;
        rand spi_ss_ctrl_reg  SS_CTRL;
        rand spi_int_en_reg   INT_EN;
             spi_int_stat_reg INT_STAT;  // W1C — HW-driven, no rand
        rand spi_delay_reg    DELAY;
 
        // ── The single APB register map ────────────────────────────────────
        uvm_reg_map apb_map;
 
        function new(string name = "spi_reg_block");
            super.new(name, UVM_NO_COVERAGE);
        endfunction
 
        function void build();
            // ── Create and configure every register ───────────────────────
            CTRL     = spi_ctrl_reg    ::type_id::create("CTRL");
            STATUS   = spi_status_reg  ::type_id::create("STATUS");
            TX_DATA  = spi_tx_data_reg ::type_id::create("TX_DATA");
            RX_DATA  = spi_rx_data_reg ::type_id::create("RX_DATA");
            CLK_DIV  = spi_clk_div_reg ::type_id::create("CLK_DIV");
            SS_CTRL  = spi_ss_ctrl_reg ::type_id::create("SS_CTRL");
            INT_EN   = spi_int_en_reg  ::type_id::create("INT_EN");
            INT_STAT = spi_int_stat_reg::type_id::create("INT_STAT");
            DELAY    = spi_delay_reg   ::type_id::create("DELAY");
 
            // configure(parent_block, reg_map_hdl_path, unmapped)
            // hdl_path "" — we use hierarchical backdoor separately if needed
            CTRL    .configure(this, null, "");   CTRL    .build();
            STATUS  .configure(this, null, "");   STATUS  .build();
            TX_DATA .configure(this, null, "");   TX_DATA .build();
            RX_DATA .configure(this, null, "");   RX_DATA .build();
            CLK_DIV .configure(this, null, "");   CLK_DIV .build();
            SS_CTRL .configure(this, null, "");   SS_CTRL .build();
            INT_EN  .configure(this, null, "");   INT_EN  .build();
            INT_STAT.configure(this, null, "");   INT_STAT.build();
            DELAY   .configure(this, null, "");   DELAY   .build();
 
            // ── Build the APB map ─────────────────────────────────────────
            // create_map(name, base_addr, n_bytes, endian, byte_addressing)
            apb_map = create_map("apb_map", 'h0, 4, UVM_LITTLE_ENDIAN, 1);
 
            // add_reg(reg_handle, offset, rights)
            // Offsets from spec §3
            apb_map.add_reg(CTRL,     'h00, "RW");
            apb_map.add_reg(STATUS,   'h04, "RO");
            apb_map.add_reg(TX_DATA,  'h08, "WO");
            apb_map.add_reg(RX_DATA,  'h0C, "RO");
            apb_map.add_reg(CLK_DIV,  'h10, "RW");
            apb_map.add_reg(SS_CTRL,  'h14, "RW");
            apb_map.add_reg(INT_EN,   'h18, "RW");
            apb_map.add_reg(INT_STAT, 'h1C, "RW");
            apb_map.add_reg(DELAY,    'h20, "RW");

            // Add the base HDL path for the entire block (from spec section 2.1)
            add_hdl_path("dut_wrapper.u_dut.u_regfile", "RTL");
            
 
            // Prevent any further structural changes
            lock_model();
        endfunction
 
        // ── Convenience: reset all register mirrors to spec reset values ──
        // Call this after PRESETn deasserts in your reset sequence.
        function void reset_model();
            // uvm_reg_block::reset() walks all registers and resets mirrors
            this.reset("HARD");
        endfunction
 
    endclass
endpackage