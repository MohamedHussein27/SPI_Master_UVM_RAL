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
// =========================================================================
// spi_reg_block_pkg.sv  —  uvm_reg_block for spi_master
// =========================================================================
package spi_reg_block_pkg;
    import uvm_pkg::*;
    import spi_regs_pkg::*;
    `include "uvm_macros.svh"
    
    class spi_reg_block extends uvm_reg_block;
        `uvm_object_utils(spi_reg_block)
    
        rand spi_ctrl_reg     CTRL;
                spi_status_reg   STATUS;   
                spi_tx_data_reg  TX_DATA;  
                spi_rx_data_reg  RX_DATA;  
        rand spi_clk_div_reg  CLK_DIV;
        rand spi_ss_ctrl_reg  SS_CTRL;
        rand spi_int_en_reg   INT_EN;
                spi_int_stat_reg INT_STAT; 
        rand spi_delay_reg    DELAY;
    
        uvm_reg_map apb_map;
    
        function new(string name = "spi_reg_block");
            super.new(name, UVM_NO_COVERAGE);
        endfunction
    
        function void build();
            // ── Create every register ─────────────────────────────────────
            CTRL     = spi_ctrl_reg    ::type_id::create("CTRL");
            STATUS   = spi_status_reg  ::type_id::create("STATUS");
            TX_DATA  = spi_tx_data_reg ::type_id::create("TX_DATA");
            RX_DATA  = spi_rx_data_reg ::type_id::create("RX_DATA");
            CLK_DIV  = spi_clk_div_reg ::type_id::create("CLK_DIV");
            SS_CTRL  = spi_ss_ctrl_reg ::type_id::create("SS_CTRL");
            INT_EN   = spi_int_en_reg  ::type_id::create("INT_EN");
            INT_STAT = spi_int_stat_reg::type_id::create("INT_STAT");
            DELAY    = spi_delay_reg   ::type_id::create("DELAY");

            CTRL.build();
            STATUS.build();
            TX_DATA.build();
            RX_DATA.build();
            CLK_DIV.build();
            SS_CTRL.build();
            INT_EN.build();
            INT_STAT.build();
            DELAY.build();
    
            // ── Register Configuration (.configure) ───────────────────────
            // Argument 1: parent_block (always 'this' for top-level registers)
            // Argument 2: reg_file_pointer (null because we use the block's map directly)
            // Argument 3: hdl_path (the exact physical signal name in the RTL for backdoor access)
            
            // Group A: Direct physical registers (peek and poke will work perfectly)
            CLK_DIV .configure(this, null, "clk_div");   
            INT_EN  .configure(this, null, "int_en");    
            INT_STAT.configure(this, null, "int_stat");  
            DELAY   .configure(this, null, "delay_cfg"); 
            
            // Group B: Combinational wires (Reverted to empty strings for slice mapping)
            CTRL    .configure(this, null, "");   
            STATUS  .configure(this, null, ""); 
            SS_CTRL .configure(this, null, "");
            
            // Group C: Unpacked memory arrays (requires custom FIFO backdoor handling)
            TX_DATA .configure(this, null, "tx_mem");
            RX_DATA .configure(this, null, "rx_mem");
    
            // ── Build the APB map ─────────────────────────────────────────
            apb_map = create_map("apb_map", 'h0, 4, UVM_LITTLE_ENDIAN, 1);
    
            apb_map.add_reg(CTRL,     'h00, "RW");
            apb_map.add_reg(STATUS,   'h04, "RO");
            apb_map.add_reg(TX_DATA,  'h08, "WO");
            apb_map.add_reg(RX_DATA,  'h0C, "RO");
            apb_map.add_reg(CLK_DIV,  'h10, "RW");
            apb_map.add_reg(SS_CTRL,  'h14, "RW");
            apb_map.add_reg(INT_EN,   'h18, "RW");
            apb_map.add_reg(INT_STAT, 'h1C, "RW");
            apb_map.add_reg(DELAY,    'h20, "RW");

            // Base HDL path for the entire block (appended before the register strings)
            add_hdl_path("tb_top.u_dut.u_regfile", "RTL");
            
            lock_model();
        endfunction
    
        function void reset_model();
            this.reset("HARD");
        endfunction
    
    endclass
endpackage