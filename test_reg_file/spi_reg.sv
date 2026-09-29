// =============================================================================
// spi_regs_pkg.sv  —  All 9 uvm_reg subclasses for spi_master
//
// Offsets match spec §3 register map exactly:
//   0x00 CTRL     R/W
//   0x04 STATUS   RO
//   0x08 TX_DATA  WO
//   0x0C RX_DATA  RO
//   0x10 CLK_DIV  R/W
//   0x14 SS_CTRL  R/W
//   0x18 INT_EN   R/W
//   0x1C INT_STAT R/W1C
//   0x20 DELAY    R/W
// =============================================================================
package spi_regs_pkg;
    import uvm_pkg::*;
    `include "uvm_macros.svh"
 
    // =========================================================================
    // CTRL  0x00  R/W  reset=0x00000000
    // [7:6] WIDTH   [5] LOOPBACK   [4] LSB_FIRST
    // [3:2] MODE    [1] MSTR       [0] EN
    // =========================================================================
    // =========================================================================
    // CTRL  0x00  R/W  reset=0x00000000
    // =========================================================================
    class spi_ctrl_reg extends uvm_reg;
        `uvm_object_utils(spi_ctrl_reg)
 
        rand uvm_reg_field EN;
        rand uvm_reg_field MSTR;
        rand uvm_reg_field MODE;
        rand uvm_reg_field LSB_FIRST;
        rand uvm_reg_field LOOPBACK;
        rand uvm_reg_field WIDTH;
 
        function new(string name = "spi_ctrl_reg");
            super.new(name, 32, UVM_NO_COVERAGE);
        endfunction
 
        function void build();
            EN        = uvm_reg_field::type_id::create("EN");
            MSTR      = uvm_reg_field::type_id::create("MSTR");
            MODE      = uvm_reg_field::type_id::create("MODE");
            LSB_FIRST = uvm_reg_field::type_id::create("LSB_FIRST");
            LOOPBACK  = uvm_reg_field::type_id::create("LOOPBACK");
            WIDTH     = uvm_reg_field::type_id::create("WIDTH");

            EN       .configure(this, 1, 0, "RW", 0, 1'b0, 1, 1, 0);
            MSTR     .configure(this, 1, 1, "RW", 0, 1'b0, 1, 1, 0);
            MODE     .configure(this, 2, 2, "RW", 0, 2'b0, 1, 1, 0);
            LSB_FIRST.configure(this, 1, 4, "RW", 0, 1'b0, 1, 1, 0);
            LOOPBACK .configure(this, 1, 5, "RW", 0, 1'b0, 1, 1, 0);
            WIDTH    .configure(this, 2, 6, "RW", 0, 2'b0, 1, 1, 0);

            // ── CORRECTED Backdoor Slices ──
            // Arguments: ("RTL_signal_name", offset_inside_32b_register, bit_width)
            this.add_hdl_path_slice("ctrl_en",        0, 1);
            this.add_hdl_path_slice("ctrl_mstr",      1, 1);
            this.add_hdl_path_slice("ctrl_mode",      2, 2);
            this.add_hdl_path_slice("ctrl_lsb_first", 4, 1);
            this.add_hdl_path_slice("ctrl_loopback",  5, 1);
            this.add_hdl_path_slice("ctrl_width",     6, 2);
        endfunction
    endclass
 
    // =========================================================================
    // STATUS  0x04  RO  reset=0x00000012
    // [6] RX_OVF  [5] TX_OVF  [4] RX_EMPTY  [3] RX_FULL
    // [2] TX_EMPTY [1] TX_FULL [0] BUSY
    // =========================================================================
    class spi_status_reg extends uvm_reg;
        `uvm_object_utils(spi_status_reg)
 
        uvm_reg_field BUSY;
        uvm_reg_field TX_FULL;
        uvm_reg_field TX_EMPTY;
        uvm_reg_field RX_FULL;
        uvm_reg_field RX_EMPTY;
        uvm_reg_field TX_OVF;
        uvm_reg_field RX_OVF;
 
        function new(string name = "spi_status_reg");
            super.new(name, 32, UVM_NO_COVERAGE);
        endfunction
 
        function void build();
            BUSY     = uvm_reg_field::type_id::create("BUSY");
            TX_FULL  = uvm_reg_field::type_id::create("TX_FULL");
            TX_EMPTY = uvm_reg_field::type_id::create("TX_EMPTY");
            RX_FULL  = uvm_reg_field::type_id::create("RX_FULL");
            RX_EMPTY = uvm_reg_field::type_id::create("RX_EMPTY");
            TX_OVF   = uvm_reg_field::type_id::create("TX_OVF");
            RX_OVF   = uvm_reg_field::type_id::create("RX_OVF");
            // volatile=1 because HW updates these independently
            BUSY    .configure(this, 1, 0, "RO", 1, 1'b0, 1, 0, 0);
            TX_FULL .configure(this, 1, 1, "RO", 1, 1'b0, 1, 0, 0);
            TX_EMPTY.configure(this, 1, 2, "RO", 1, 1'b1, 1, 0, 0); // reset=1
            RX_FULL .configure(this, 1, 3, "RO", 1, 1'b0, 1, 0, 0);
            RX_EMPTY.configure(this, 1, 4, "RO", 1, 1'b1, 1, 0, 0); // reset=1
            TX_OVF  .configure(this, 1, 5, "RO", 1, 1'b0, 1, 0, 0);
            RX_OVF  .configure(this, 1, 6, "RO", 1, 1'b0, 1, 0, 0);

            // ── NEW: Map the entire 32-bit register to the flat RTL wire ──
            this.add_hdl_path_slice("status_word", 0, 32);
        endfunction
    endclass
 
    // =========================================================================
    // TX_DATA  0x08  WO  reset=0x00000000
    // Write pushes PWDATA[WIDTH-1:0] into TX FIFO. Reads return 0.
    // =========================================================================
    class spi_tx_data_reg extends uvm_reg;
        `uvm_object_utils(spi_tx_data_reg)
 
        rand uvm_reg_field WDATA;
 
        function new(string name = "spi_tx_data_reg");
            super.new(name, 32, UVM_NO_COVERAGE);
        endfunction
 
        function void build();
            WDATA = uvm_reg_field::type_id::create("WDATA");
            // WO: writes push to FIFO; reads return 0 (no readback)
            // has_reset=0 because it's a FIFO push port, not a storage register
            WDATA.configure(this, 32, 0, "WO", 1, 32'h0, 0, 1, 0); // volatile=1 because it has side-effect on write, no storage, no reset
        endfunction
    endclass
 
    // =========================================================================
    // RX_DATA  0x0C  RO  reset=0x00000000
    // Reads pop one entry from RX FIFO. Writes ignored.
    // =========================================================================
    class spi_rx_data_reg extends uvm_reg;
        `uvm_object_utils(spi_rx_data_reg)
 
        uvm_reg_field RDATA;
 
        function new(string name = "spi_rx_data_reg");
            super.new(name, 32, UVM_NO_COVERAGE);
        endfunction
 
        function void build();
            RDATA = uvm_reg_field::type_id::create("RDATA");
            // volatile=1: value changes every read (FIFO pop side-effect)
            RDATA.configure(this, 32, 0, "RO", 1, 32'h0, 0, 0, 0);
        endfunction
    endclass
 
    // =========================================================================
    // CLK_DIV  0x10  R/W  reset=0x00000000
    // [15:0] DIV —  SCLK = PCLK / (2*(DIV+1))
    // =========================================================================
    class spi_clk_div_reg extends uvm_reg;
        `uvm_object_utils(spi_clk_div_reg)
 
        rand uvm_reg_field DIV;
 
        function new(string name = "spi_clk_div_reg");
            super.new(name, 32, UVM_NO_COVERAGE);
        endfunction
 
        function void build();
            DIV = uvm_reg_field::type_id::create("DIV");
            DIV.configure(this, 16, 0, "RW", 0, 16'h0, 1, 1, 0);
        endfunction
    endclass
 
    // =========================================================================
    // SS_CTRL  0x14  R/W  reset=0x00000000
    // [7:4] SS_VAL   [3:0] SS_EN
    // SS_n[i] = !SS_EN[i] | SS_VAL[i]
    // =========================================================================
    class spi_ss_ctrl_reg extends uvm_reg;
        `uvm_object_utils(spi_ss_ctrl_reg)
 
        rand uvm_reg_field SS_EN;
        rand uvm_reg_field SS_VAL;
 
        function new(string name = "spi_ss_ctrl_reg");
            super.new(name, 32, UVM_NO_COVERAGE);
        endfunction
 
        function void build();
            SS_EN  = uvm_reg_field::type_id::create("SS_EN");
            SS_VAL = uvm_reg_field::type_id::create("SS_VAL");

            SS_EN .configure(this, 4, 0, "RW", 0, 4'h0, 1, 1, 0);
            SS_VAL.configure(this, 4, 4, "RW", 0, 4'h0, 1, 1, 0);

            // ── Backdoor Slices ──
            this.add_hdl_path_slice("ss_en", 0, 4);
            this.add_hdl_path_slice("ss_val", 4, 4);
        endfunction
    endclass
 
    // =========================================================================
    // INT_EN  0x18  R/W  reset=0x00000000
    // [4] TRANSFER_DONE  [3] RX_OVF  [2] TX_OVF  [1] RX_FULL  [0] TX_EMPTY
    // =========================================================================
    class spi_int_en_reg extends uvm_reg;
        `uvm_object_utils(spi_int_en_reg)
 
        rand uvm_reg_field TX_EMPTY_EN;
        rand uvm_reg_field RX_FULL_EN;
        rand uvm_reg_field TX_OVF_EN;
        rand uvm_reg_field RX_OVF_EN;
        rand uvm_reg_field DONE_EN;
 
        function new(string name = "spi_int_en_reg");
            super.new(name, 32, UVM_NO_COVERAGE);
        endfunction
 
        function void build();
            TX_EMPTY_EN = uvm_reg_field::type_id::create("TX_EMPTY_EN");
            RX_FULL_EN  = uvm_reg_field::type_id::create("RX_FULL_EN");
            TX_OVF_EN   = uvm_reg_field::type_id::create("TX_OVF_EN");
            RX_OVF_EN   = uvm_reg_field::type_id::create("RX_OVF_EN");
            DONE_EN     = uvm_reg_field::type_id::create("DONE_EN");
            TX_EMPTY_EN.configure(this, 1, 0, "RW", 0, 1'b0, 1, 1, 0);
            RX_FULL_EN .configure(this, 1, 1, "RW", 0, 1'b0, 1, 1, 0);
            TX_OVF_EN  .configure(this, 1, 2, "RW", 0, 1'b0, 1, 1, 0);
            RX_OVF_EN  .configure(this, 1, 3, "RW", 0, 1'b0, 1, 1, 0);
            DONE_EN    .configure(this, 1, 4, "RW", 0, 1'b0, 1, 1, 0);
        endfunction
    endclass
 
    // =========================================================================
    // INT_STAT  0x1C  R/W1C  reset=0x00000000
    // Same bit map as INT_EN. Writing 1 clears the bit; writing 0 has no effect.
    // volatile=1: HW sets bits independently of software writes.
    // =========================================================================
    class spi_int_stat_reg extends uvm_reg;
        `uvm_object_utils(spi_int_stat_reg)
 
        uvm_reg_field TX_EMPTY_STAT;
        uvm_reg_field RX_FULL_STAT;
        uvm_reg_field TX_OVF_STAT;
        uvm_reg_field RX_OVF_STAT;
        uvm_reg_field DONE_STAT;
 
        function new(string name = "spi_int_stat_reg");
            super.new(name, 32, UVM_NO_COVERAGE);
        endfunction
 
        function void build();
            TX_EMPTY_STAT = uvm_reg_field::type_id::create("TX_EMPTY_STAT");
            RX_FULL_STAT  = uvm_reg_field::type_id::create("RX_FULL_STAT");
            TX_OVF_STAT   = uvm_reg_field::type_id::create("TX_OVF_STAT");
            RX_OVF_STAT   = uvm_reg_field::type_id::create("RX_OVF_STAT");
            DONE_STAT     = uvm_reg_field::type_id::create("DONE_STAT");
            // "W1C" access type: write 1 clears, write 0 no effect (R17)
            // volatile=1: HW sets bits from events (R18 race handled by HW)
            TX_EMPTY_STAT.configure(this, 1, 0, "W1C", 1, 1'b0, 1, 0, 0);
            RX_FULL_STAT .configure(this, 1, 1, "W1C", 1, 1'b0, 1, 0, 0);
            TX_OVF_STAT  .configure(this, 1, 2, "W1C", 1, 1'b0, 1, 0, 0);
            RX_OVF_STAT  .configure(this, 1, 3, "W1C", 1, 1'b0, 1, 0, 0);
            DONE_STAT    .configure(this, 1, 4, "W1C", 1, 1'b0, 1, 0, 0);
        endfunction
    endclass
 
    // =========================================================================
    // DELAY  0x20  R/W  reset=0x00000000
    // [7:0] DELAY_VAL — inter-transfer gap in SCLK half-cycles
    // =========================================================================
    class spi_delay_reg extends uvm_reg;
        `uvm_object_utils(spi_delay_reg)
 
        rand uvm_reg_field DELAY_VAL;
 
        function new(string name = "spi_delay_reg");
            super.new(name, 32, UVM_NO_COVERAGE);
        endfunction
 
        function void build();
            DELAY_VAL = uvm_reg_field::type_id::create("DELAY_VAL");
            DELAY_VAL.configure(this, 8, 0, "RW", 0, 8'h0, 1, 1, 0);
        endfunction
    endclass
 
endpackage