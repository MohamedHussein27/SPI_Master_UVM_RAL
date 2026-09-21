// =============================================================================
// spi_seq_pkg.sv
// =============================================================================
// VOLATILE RULES APPLIED IN THIS FILE
// ─────────────────────────────────────
// volatile=0  → RAL updates mirror after every frontdoor read
//               → safe to compare get_mirrored_value() against PRDATA
//               → applies to: CTRL, STATUS, CLK_DIV, SS_CTRL,
//                              INT_EN, DELAY
//
// volatile=1  → RAL does NOT update mirror after read (HW may change value)
//               → must use PRDATA (rdata) directly, never get_mirrored_value()
//               → applies to: TX_DATA (WO FIFO push), RX_DATA (RO FIFO pop),
//                              INT_STAT (HW sets bits from events)
//
// STATUS is volatile=0: its bits reflect FIFO pointers and FSM state but
// they are registered outputs that only change on clock edges driven by
// APB/core logic — they do not change between the read and the mirror update.
// =============================================================================

`ifndef SPI_CHK
`define SPI_CHK(s, label) \
    if ((s) != UVM_IS_OK) \
        `uvm_error(get_full_name(), \
            $sformatf("[%s] RAL status=%s (expected UVM_IS_OK)", label, s.name()))
`endif

package spi_seq_pkg;
    import uvm_pkg::*;
    import spi_regs_pkg::*;
    import spi_reg_block_pkg::*;
    import apb_seq_item_pkg::*;
    import apb_config_obj_pkg::*;
    `include "uvm_macros.svh"

    // =========================================================================
    // spi_base_seq — parent for all sequences
    // =========================================================================
    class spi_base_seq extends uvm_reg_sequence;
        `uvm_object_utils(spi_base_seq)

        uvm_status_e   status;
        uvm_reg_data_t rdata;

        function new(string name = "spi_base_seq");
            super.new(name);
        endfunction

        task get_model();
            apb_config_obj cfg;
            if (!uvm_config_db #(apb_config_obj)::get(
                    null, get_full_name(), "CFG", cfg))
                `uvm_fatal(get_full_name(), "CFG not found in config_db")
            if (cfg.reg_model == null)
                `uvm_fatal(get_full_name(), "cfg.reg_model is null")
            model = cfg.reg_model;
        endtask

        function spi_reg_block spi_model();
            spi_reg_block m;
            if (!$cast(m, model)) // csdtimg ( making m = model that is in the configuration object)
                `uvm_fatal(get_full_name(), "model is not spi_reg_block")
            return m;
        endfunction

        // Poll STATUS until BUSY=0 and TX_EMPTY=1.
        // Uses rdata directly — STATUS volatile=0 so mirror would also work,
        // but live polling needs the freshest hardware value from PRDATA.
        task wait_done(spi_reg_block rm, int max_polls = 50);
            int cnt = 0;
            do begin
                rm.STATUS.read(status, rdata, UVM_FRONTDOOR);
                `SPI_CHK(status, "STATUS poll")
                if (++cnt > max_polls)
                    `uvm_fatal(get_full_name(), "wait_done: timeout")
                `uvm_info("wait_done", $sformatf("data read from the STATUS reg %0d", rdata), UVM_MEDIUM)
            end while (rdata[0] || !rdata[2]);
        endtask
    endclass

    // =========================================================================
    // apb_reset_sequence
    // Sends raw apb_seq_items with PRESETn=0 through the driver.
    // After deassert, resets RAL mirrors via model.reset("HARD").
    // =========================================================================
    class apb_reset_sequence extends spi_base_seq;
        `uvm_object_utils(apb_reset_sequence)

        int unsigned reset_cycles = 5;

        function new(string name = "apb_reset_sequence");
            super.new(name);
        endfunction

        task body();
            apb_seq_item tr;

            `uvm_info("Reset asserted", "reset cycles begin", UVM_LOW)

            repeat (reset_cycles) begin
                tr = apb_seq_item::type_id::create("rst_item");
                start_item(tr);
                tr.PRESETn = 1'b0;
                tr.PSEL    = 1'b0;
                tr.PENABLE = 1'b0;
                tr.PWRITE  = 1'b0;
                tr.PADDR   = 8'h0;
                tr.PWDATA  = 32'h0;
                finish_item(tr);
            end

            tr = apb_seq_item::type_id::create("deassert_item");
            start_item(tr);
            tr.PRESETn = 1'b1;
            tr.PSEL    = 1'b0;
            tr.PENABLE = 1'b0;
            tr.PWRITE  = 1'b0;
            tr.PADDR   = 8'h0;
            tr.PWDATA  = 32'h0;
            finish_item(tr);

            get_model();
            // Resets every field's mirror to the reset_val from configure()
            model.reset("HARD");
            `uvm_info("RESET_SEQ",
                $sformatf("Reset deasserted after %0d cycles, mirrors reset", reset_cycles),
                UVM_LOW)
        endtask
    endclass

    // =========================================================================
    // spi_reg_reset_check_seq  —  R2: all registers return reset values
    //
    // CHANGED FROM PREVIOUS VERSION:
    //   STATUS: now uses get_mirrored_value() after read (volatile=0 → mirror
    //           is updated by the read → comparison is valid)
    //   TX_DATA, RX_DATA: still use rdata directly (volatile=1 → mirror
    //                     not updated → must use PRDATA)
    // =========================================================================
    class spi_reg_reset_check_seq extends spi_base_seq;
        `uvm_object_utils(spi_reg_reset_check_seq)

        function new(string name = "spi_reg_reset_check_seq");
            super.new(name);
        endfunction

        // For volatile=0 registers: compare PRDATA against mirror.
        // After a frontdoor read, mirror == PRDATA (RAL updated it).
        // Also compare mirror against get_reset() to confirm reset was applied.
        function void check_nonvolatile(string         reg_name,
                                         uvm_reg        reg_h,
                                         uvm_reg_data_t rdata_in,
                                         uvm_reg_data_t mask);
            uvm_reg_data_t mirror = reg_h.get_mirrored_value();
            uvm_reg_data_t exp    = reg_h.get_reset("HARD");
            // PRDATA vs reset value
            if ((rdata_in & mask) !== (exp & mask))
                `uvm_error("RESET_CHK",
                    $sformatf("R2 FAIL  %-10s  PRDATA=0x%08h  exp_reset=0x%08h  mask=0x%08h",
                        reg_name, rdata_in & mask, exp & mask, mask))
            else
                `uvm_info("RESET_CHK",
                    $sformatf("R2 PASS  %-10s  PRDATA=0x%08h", reg_name, rdata_in & mask),
                    UVM_LOW)
            // Mirror vs PRDATA (predictor/read should have synced them)
            if ((mirror & mask) !== (rdata_in & mask))
                `uvm_error("RESET_CHK",
                    $sformatf("MIRROR FAIL  %-10s  mirror=0x%08h  PRDATA=0x%08h",
                        reg_name, mirror & mask, rdata_in & mask))
        endfunction

        // For volatile=1 registers: compare PRDATA against expected value only.
        // Do NOT call get_mirrored_value() — mirror was not updated by the read.
        function void check_volatile(string         reg_name,
                                      uvm_reg_data_t rdata_in,
                                      uvm_reg_data_t exp,
                                      uvm_reg_data_t mask);
            if ((rdata_in & mask) !== (exp & mask))
                `uvm_error("RESET_CHK",
                    $sformatf("R2 FAIL  %-10s  PRDATA=0x%08h  exp=0x%08h  mask=0x%08h",
                        reg_name, rdata_in & mask, exp & mask, mask))
            else
                `uvm_info("RESET_CHK",
                    $sformatf("R2 PASS  %-10s  PRDATA=0x%08h (volatile, no mirror check)",
                        reg_name, rdata_in & mask), UVM_LOW)
        endfunction

        task body();
            spi_reg_block rm;
            get_model();
            rm = spi_model();
            `uvm_info("RESET_CHK", "=== R2: Register Reset Value Check ===", UVM_LOW)

            // ── CTRL  volatile=0  reset=0x00 ────────────────────────────────
            rm.CTRL.read(status, rdata, UVM_FRONTDOOR);
            `SPI_CHK(status, "CTRL read")
            check_nonvolatile("CTRL", rm.CTRL, rdata, 32'hFF);

            // ── STATUS  volatile=1  reset=0x12 ──────────────────────────────
            // CHANGED: now uses check_nonvolatile — mirror is valid after read
            rm.STATUS.read(status, rdata, UVM_FRONTDOOR);
            `SPI_CHK(status, "STATUS read")
            check_volatile("STATUS", rm.STATUS, rdata, 32'h7F);

            // ── TX_DATA  volatile=1  WO  reset value = 0 ────────────────────
            // UNCHANGED: volatile=1 → use PRDATA directly, skip mirror
            rm.TX_DATA.read(status, rdata, UVM_FRONTDOOR);
            `SPI_CHK(status, "TX_DATA read")
            check_volatile("TX_DATA", rdata, 32'h0, 32'hFFFF_FFFF);

            // ── RX_DATA  volatile=1  RO FIFO  reads 0 when empty ────────────
            // UNCHANGED: volatile=1 → use PRDATA directly, skip mirror
            rm.RX_DATA.read(status, rdata, UVM_FRONTDOOR);
            `SPI_CHK(status, "RX_DATA read")
            check_volatile("RX_DATA", rdata, 32'h0, 32'hFFFF_FFFF);

            // ── CLK_DIV  volatile=0  reset=0x0000 ───────────────────────────
            rm.CLK_DIV.read(status, rdata, UVM_FRONTDOOR);
            `SPI_CHK(status, "CLK_DIV read")
            check_nonvolatile("CLK_DIV", rm.CLK_DIV, rdata, 32'hFFFF);

            // ── SS_CTRL  volatile=0  reset=0x00 ─────────────────────────────
            rm.SS_CTRL.read(status, rdata, UVM_FRONTDOOR);
            `SPI_CHK(status, "SS_CTRL read")
            check_nonvolatile("SS_CTRL", rm.SS_CTRL, rdata, 32'hFF);

            // ── INT_EN  volatile=0  reset=0x00 ──────────────────────────────
            rm.INT_EN.read(status, rdata, UVM_FRONTDOOR);
            `SPI_CHK(status, "INT_EN read")
            check_nonvolatile("INT_EN", rm.INT_EN, rdata, 32'h1F);

            // ── INT_STAT  volatile=1  reset=0x00 ────────────────────────────
            // UNCHANGED: volatile=1 (HW sets bits) → use PRDATA directly
            rm.INT_STAT.read(status, rdata, UVM_FRONTDOOR);
            `SPI_CHK(status, "INT_STAT read")
            check_volatile("INT_STAT", rdata, 32'h0, 32'h1F);

            // ── DELAY  volatile=0  reset=0x00 ───────────────────────────────
            rm.DELAY.read(status, rdata, UVM_FRONTDOOR);
            `SPI_CHK(status, "DELAY read")
            check_nonvolatile("DELAY", rm.DELAY, rdata, 32'hFF);

            `uvm_info("RESET_CHK", "=== R2 complete ===", UVM_LOW)
        endtask
    endclass

    // =========================================================================
    // spi_rw_readback_seq  —  R1: write then readback all R/W registers
    //
    // CHANGED FROM PREVIOUS VERSION:
    //   write_read_check now compares rdata against get_mirrored_value()
    //   for all registers here — all R/W registers in this sequence are
    //   volatile=0 (CTRL, CLK_DIV, SS_CTRL, INT_EN, DELAY), so the mirror
    //   is valid after every read and the comparison is correct.
    //   TX_DATA (WO) and RX_DATA (RO) are not tested here — they have
    //   no R/W readback by definition.
    // =========================================================================
    class spi_rw_readback_seq extends spi_base_seq;
        `uvm_object_utils(spi_rw_readback_seq)

        function new(string name = "spi_rw_readback_seq");
            super.new(name);
        endfunction

        // volatile=0 write-read-check:
        //   1. write wdata → mirror updated to wdata
        //   2. read back   → mirror updated to PRDATA (should still be wdata)
        //   3. check PRDATA == wdata & mask  (R1)
        //   4. check mirror == PRDATA        (predictor in sync)
        task write_read_check(uvm_reg        reg_h,
                               string          reg_name,
                               uvm_reg_data_t  wdata,
                               uvm_reg_data_t  mask);
            uvm_reg_data_t rd;

            // CHANGED: reg_h.write() is uvm_reg built-in, not defined by us.
            // After write completes, mirror = wdata (for volatile=0 fields).
            reg_h.write(status, wdata, UVM_FRONTDOOR);
            `SPI_CHK(status, $sformatf("%s write", reg_name))

            // After read completes, mirror is refreshed from PRDATA.
            reg_h.read(status, rd, UVM_FRONTDOOR);
            `SPI_CHK(status, $sformatf("%s read", reg_name))

            // R1: DUT readback must equal what was written
            if ((rd & mask) !== (wdata & mask))
                `uvm_error("RW_READBACK",
                    $sformatf("R1 FAIL  %-12s  DUT=0x%08h  exp=0x%08h  mask=0x%08h",
                        reg_name, rd & mask, wdata & mask, mask))
            else
                `uvm_info("RW_READBACK",
                    $sformatf("R1 PASS  %-12s  0x%08h", reg_name, rd & mask), UVM_LOW)

            // CHANGED: mirror comparison now present — valid because volatile=0
            // After the read above, get_mirrored_value() == rd (RAL updated it)
            if ((reg_h.get_mirrored_value() & mask) !== (rd & mask))
                `uvm_error("RW_READBACK",
                    $sformatf("MIRROR FAIL  %-12s  mirror=0x%08h  PRDATA=0x%08h",
                        reg_name,
                        reg_h.get_mirrored_value() & mask, rd & mask))
            else
                `uvm_info("RW_READBACK",
                    $sformatf("MIRROR OK  %-12s  0x%08h", reg_name,
                        reg_h.get_mirrored_value() & mask), UVM_HIGH)
        endtask

        task body();
            spi_reg_block rm;
            get_model();
            rm = spi_model();
            `uvm_info("RW_READBACK", "=== R1: R/W Register Readback ===", UVM_LOW)

            // ── CTRL  mask=0xFF  avoid WIDTH=2'b11 (reserved, spec §8.3) ────
            write_read_check(rm.CTRL, "CTRL_0xBF",   32'h0000_00BF, 32'hFF);
            write_read_check(rm.CTRL, "CTRL_0x00",   32'h0000_0000, 32'hFF);
            write_read_check(rm.CTRL, "CTRL_EN",     32'h0000_0001, 32'hFF);
            write_read_check(rm.CTRL, "CTRL_MSTR",   32'h0000_0002, 32'hFF);
            write_read_check(rm.CTRL, "CTRL_MODE0",  32'h0000_0004, 32'hFF);
            write_read_check(rm.CTRL, "CTRL_MODE1",  32'h0000_0008, 32'hFF);
            write_read_check(rm.CTRL, "CTRL_LSB",    32'h0000_0010, 32'hFF);
            write_read_check(rm.CTRL, "CTRL_LB",     32'h0000_0020, 32'hFF);
            write_read_check(rm.CTRL, "CTRL_W8",     32'h0000_0000, 32'hFF);
            write_read_check(rm.CTRL, "CTRL_W16",    32'h0000_0040, 32'hFF);
            write_read_check(rm.CTRL, "CTRL_W32",    32'h0000_0080, 32'hFF);
            write_read_check(rm.CTRL, "CTRL_final",  32'h0000_0000, 32'hFF);

            // ── CLK_DIV  mask=0xFFFF ─────────────────────────────────────────
            write_read_check(rm.CLK_DIV, "CLK_DIV_max",   32'h0000_FFFF, 32'hFFFF);
            write_read_check(rm.CLK_DIV, "CLK_DIV_0",     32'h0000_0000, 32'hFFFF);
            write_read_check(rm.CLK_DIV, "CLK_DIV_1",     32'h0000_0001, 32'hFFFF);
            write_read_check(rm.CLK_DIV, "CLK_DIV_A5A5",  32'h0000_A5A5, 32'hFFFF);
            write_read_check(rm.CLK_DIV, "CLK_DIV_5A5A",  32'h0000_5A5A, 32'hFFFF);
            write_read_check(rm.CLK_DIV, "CLK_DIV_255",   32'h0000_00FF, 32'hFFFF);
            write_read_check(rm.CLK_DIV, "CLK_DIV_1024",  32'h0000_0400, 32'hFFFF);
            write_read_check(rm.CLK_DIV, "CLK_DIV_final", 32'h0000_0000, 32'hFFFF);

            // ── SS_CTRL  mask=0xFF ───────────────────────────────────────────
            write_read_check(rm.SS_CTRL, "SS_CTRL_0xFF",     32'h0000_00FF, 32'hFF);
            write_read_check(rm.SS_CTRL, "SS_CTRL_0x00",     32'h0000_0000, 32'hFF);
            write_read_check(rm.SS_CTRL, "SS_CTRL_EN_only",  32'h0000_000F, 32'hFF);
            write_read_check(rm.SS_CTRL, "SS_CTRL_VAL_only", 32'h0000_00F0, 32'hFF);
            for (int i = 0; i < 4; i++) begin
                write_read_check(rm.SS_CTRL, $sformatf("SS_CTRL_en%0d",  i),
                                 32'(1 << i),       32'hFF);
                write_read_check(rm.SS_CTRL, $sformatf("SS_CTRL_val%0d", i),
                                 32'(1 << (i + 4)), 32'hFF);
            end
            write_read_check(rm.SS_CTRL, "SS_CTRL_final", 32'h0, 32'hFF);

            // ── INT_EN  mask=0x1F ────────────────────────────────────────────
            write_read_check(rm.INT_EN, "INT_EN_0x1F", 32'h0000_001F, 32'h1F);
            write_read_check(rm.INT_EN, "INT_EN_0x00", 32'h0000_0000, 32'h1F);
            for (int i = 0; i < 5; i++)
                write_read_check(rm.INT_EN, $sformatf("INT_EN[%0d]", i),
                                 32'(1 << i), 32'h1F);
            write_read_check(rm.INT_EN, "INT_EN_final", 32'h0, 32'h1F);

            // ── DELAY  mask=0xFF ─────────────────────────────────────────────
            write_read_check(rm.DELAY, "DELAY_0xFF", 32'h0000_00FF, 32'hFF);
            write_read_check(rm.DELAY, "DELAY_0x00", 32'h0000_0000, 32'hFF);
            write_read_check(rm.DELAY, "DELAY_1",    32'h0000_0001, 32'hFF);
            write_read_check(rm.DELAY, "DELAY_128",  32'h0000_0080, 32'hFF);
            write_read_check(rm.DELAY, "DELAY_A5",   32'h0000_00A5, 32'hFF);
            write_read_check(rm.DELAY, "DELAY_final",32'h0000_0000, 32'hFF);

            // Restore safe state
            rm.CTRL   .write(status, 32'h0, UVM_FRONTDOOR);
            rm.SS_CTRL.write(status, 32'h0, UVM_FRONTDOOR);
            rm.INT_EN .write(status, 32'h0, UVM_FRONTDOOR);
            rm.DELAY  .write(status, 32'h0, UVM_FRONTDOOR);
            rm.CLK_DIV.write(status, 32'h0, UVM_FRONTDOOR);

            `uvm_info("RW_READBACK", "=== R1 complete ===", UVM_LOW)
        endtask
    endclass

    // =========================================================================
    // spi_status_check_seq
    //
    // CHANGED FROM PREVIOUS VERSION:
    //   All STATUS checks now compare rdata against get_mirrored_value()
    //   instead of hardcoded constants or raw bit checks.
    //   After each rm.STATUS.read(), mirror is updated from PRDATA (volatile=0),
    //   so get_mirrored_value() == rdata at that point.
    //   This means the comparison is always rdata == get_mirrored_value(),
    //   which the scoreboard also confirms independently.
    // =========================================================================
    // =========================================================================
    // spi_status_check_seq (FIXED FOR VOLATILE=1)
    //
    // STATUS is volatile=1. The mirror is not reliable for hardware-driven flags.
    // We strictly use the PRDATA (rdata) from frontdoor reads and compare it 
    // directly against expected functional values.
    // =========================================================================
    class spi_status_check_seq extends spi_base_seq;
        `uvm_object_utils(spi_status_check_seq)

        function new(string name = "spi_status_check_seq");
            super.new(name);
        endfunction

        // Check specific STATUS bits by name, comparing ONLY against PRDATA
        function void check_status_bit(string reg_name,
                                        uvm_reg_data_t rdata_in,
                                        int bit_pos,
                                        logic exp_val);
            if (rdata_in[bit_pos] !== exp_val)
                `uvm_error("STATUS_CHK",
                    $sformatf("STATUS[%0d] FAIL  got=%0b  exp=%0b  (STATUS=0x%08h)",
                        bit_pos, rdata_in[bit_pos], exp_val, rdata_in))
            else
                `uvm_info("STATUS_CHK",
                    $sformatf("STATUS[%0d] PASS  %-10s = %0b",
                        bit_pos, reg_name, rdata_in[bit_pos]), UVM_LOW)
        endfunction

        task body();
            spi_reg_block  rm;
            get_model();
            rm = spi_model();
            `uvm_info("STATUS_CHK", "=== STATUS register checks ===", UVM_LOW)

            // ── Reset values ──────────────────────────────────────────────
            rm.STATUS.read(status, rdata, UVM_FRONTDOOR);
            `SPI_CHK(status, "STATUS reset read")
            
            check_status_bit("RX_EMPTY", rdata, 4, 1'b1);
            check_status_bit("TX_EMPTY", rdata, 2, 1'b1);
            check_status_bit("BUSY",     rdata, 0, 1'b0);
            check_status_bit("TX_FULL",  rdata, 1, 1'b0);
            check_status_bit("RX_FULL",  rdata, 3, 1'b0);

            // ── Enable and fill TX FIFO — check TX_FULL (R11) ─────────────
            rm.CLK_DIV.write(status, 32'h3,         UVM_FRONTDOOR); // SCLK = PCLK/8
            rm.CTRL   .write(status, 32'h0000_0023, UVM_FRONTDOOR); // EN, MSTR, loopback
            rm.SS_CTRL.write(status, 32'h0000_0001, UVM_FRONTDOOR);
            for (int i = 0; i < 8; i++)
                rm.TX_DATA.write(status, 32'hA0 + i, UVM_FRONTDOOR);

            rm.STATUS.read(status, rdata, UVM_FRONTDOOR);
            `SPI_CHK(status, "STATUS after 8 pushes")
            check_status_bit("TX_FULL", rdata, 1, 1'b1);

            // ── Wait for completion — BUSY=0, TX_EMPTY=1 (R7) ─────────────
            wait_done(rm);
            rm.STATUS.read(status, rdata, UVM_FRONTDOOR);
            `SPI_CHK(status, "STATUS after done")
            check_status_bit("BUSY",     rdata, 0, 1'b0);
            check_status_bit("TX_EMPTY", rdata, 2, 1'b1);

            // ── RX_FULL after 8 loopback transfers (R12) ──────────────────
            // Since we just read STATUS in wait_done, we can reuse rdata
            check_status_bit("RX_FULL", rdata, 3, 1'b1);

            // ── TX_OVF sticky bit (R13) ───────────────────────────────────
            // Refill to full then overflow
            rm.SS_CTRL.write(status, 32'h0000_0001, UVM_FRONTDOOR);
            for (int i = 0; i < 8; i++)
                rm.TX_DATA.write(status, 32'hB0 + i, UVM_FRONTDOOR);
            rm.TX_DATA.write(status, 32'hFF, UVM_FRONTDOOR); // 9th = overflow
            
            rm.STATUS.read(status, rdata, UVM_FRONTDOOR);
            `SPI_CHK(status, "STATUS TX_OVF read")
            check_status_bit("TX_OVF", rdata, 5, 1'b1);

            // TX_OVF is sticky — clear via INT_STAT W1C (not via STATUS write)
            rm.INT_STAT.write(status, 32'h0000_0004, UVM_FRONTDOOR);
            
            rm.STATUS.read(status, rdata, UVM_FRONTDOOR);
            `SPI_CHK(status, "STATUS after OVF clear")
            check_status_bit("TX_OVF_cleared", rdata, 5, 1'b0);

            // ── Cleanup ───────────────────────────────────────────────────
            wait_done(rm);
            rm.SS_CTRL.write(status, 32'h0, UVM_FRONTDOOR);
            for (int i = 0; i < 8; i++) rm.RX_DATA.read(status, rdata, UVM_FRONTDOOR);
            wait_done(rm);
            rm.SS_CTRL.write(status, 32'h0, UVM_FRONTDOOR);
            for (int i = 0; i < 8; i++) rm.RX_DATA.read(status, rdata, UVM_FRONTDOOR);
            rm.CTRL.write(status, 32'h0, UVM_FRONTDOOR);
            
            `uvm_info("STATUS_CHK", "=== STATUS complete ===", UVM_LOW)
        endtask
    endclass

    // =========================================================================
    // spi_int_stat_seq  —  R13, R16, R17
    // UNCHANGED from previous version regarding volatile:
    //   INT_STAT is volatile=1 → rdata used directly throughout
    // =========================================================================
    class spi_int_stat_seq extends spi_base_seq;
        `uvm_object_utils(spi_int_stat_seq)

        function new(string name = "spi_int_stat_seq");
            super.new(name);
        endfunction

        task body();
            spi_reg_block  rm;
            uvm_reg_data_t stat_val;
            get_model();
            rm = spi_model();
            `uvm_info("INT_STAT", "=== INT_STAT checks ===", UVM_LOW)

            rm.CLK_DIV .write(status, 32'h3,         UVM_FRONTDOOR);
            rm.CTRL    .write(status, 32'h0000_0023, UVM_FRONTDOOR);
            rm.INT_EN  .write(status, 32'h0000_001F, UVM_FRONTDOOR);
            rm.SS_CTRL .write(status, 32'h0000_0001, UVM_FRONTDOOR);
            rm.INT_STAT.write(status, 32'h001F,      UVM_FRONTDOOR); // clear

            rm.TX_DATA.write(status, 32'h55, UVM_FRONTDOOR);
            wait_done(rm);
            // volatile=1: read PRDATA into stat_val, do not use mirror
            rm.INT_STAT.read(status, stat_val, UVM_FRONTDOOR);
            if (!stat_val[4])
                `uvm_error("INT_STAT", "FAIL: TRANSFER_DONE[4] not set")
            else
                `uvm_info("INT_STAT", "PASS: TRANSFER_DONE set", UVM_LOW)

            // R17: write 0 — no effect
            rm.INT_STAT.write(status, 32'h0,    UVM_FRONTDOOR);
            rm.INT_STAT.read (status, stat_val, UVM_FRONTDOOR);
            if (!stat_val[4])
                `uvm_error("INT_STAT", "R17 FAIL: write-0 cleared TRANSFER_DONE")
            else
                `uvm_info("INT_STAT", "R17 PASS: write-0 no effect", UVM_LOW)

            // R17: write 1 — clears
            rm.INT_STAT.write(status, 32'h0000_0010, UVM_FRONTDOOR);
            rm.INT_STAT.read (status, stat_val,      UVM_FRONTDOOR);
            if (stat_val[4])
                `uvm_error("INT_STAT", "R17 FAIL: W1C did not clear TRANSFER_DONE")
            else
                `uvm_info("INT_STAT", "R17 PASS: W1C cleared", UVM_LOW)

            // R16: event captured even when INT_EN=0
            rm.INT_EN  .write(status, 32'h0,    UVM_FRONTDOOR);
            rm.INT_STAT.write(status, 32'h001F, UVM_FRONTDOOR);
            rm.TX_DATA .write(status, 32'hAA,   UVM_FRONTDOOR);
            wait_done(rm);
            rm.INT_STAT.read(status, stat_val, UVM_FRONTDOOR);
            if (!stat_val[4])
                `uvm_error("INT_STAT", "R16 FAIL: INT_STAT not captured with INT_EN=0")
            else
                `uvm_info("INT_STAT", "R16 PASS: INT_STAT set, IRQ=0 confirmed by SB", UVM_LOW)

            // ── TX_OVF (bit[2], R13) - RACE-FREE VERSION ──────────────────
            rm.INT_EN  .write(status, 32'h001F, UVM_FRONTDOOR);
            rm.INT_STAT.write(status, 32'h001F, UVM_FRONTDOOR);
            
            // 1. FREEZE THE CORE: Set EN=0 (but keep MSTR=1 and LOOPBACK=1)
            // 0x22 = 0010_0010 (Bit 0 is EN, Bit 1 is MSTR, Bit 5 is LOOPBACK)
            rm.CTRL.write(status, 32'h0000_0022, UVM_FRONTDOOR); 
            
            // 2. BLAST THE FIFO: Push 9 bytes. The FSM is frozen, so it cannot pop.
            for (int i = 0; i < 8; i++) 
                rm.TX_DATA.write(status, 32'hCC, UVM_FRONTDOOR);
            rm.TX_DATA.write(status, 32'hDD, UVM_FRONTDOOR); // 9th byte = guaranteed overflow

            // 3. CHECK THE ALARM: Verify INT_STAT trapped the overflow
            rm.INT_STAT.read(status, stat_val, UVM_FRONTDOOR);
            if (!stat_val[2])
                `uvm_error("INT_STAT", "R13 FAIL: TX_OVF not in INT_STAT (Race-free test)")
            else
                `uvm_info("INT_STAT", "R13 PASS: TX_OVF set successfully", UVM_LOW)

            // 4. UNFREEZE THE CORE: Set EN=1 so the FIFO can actually drain
            rm.CTRL.write(status, 32'h0000_0023, UVM_FRONTDOOR);

            wait_done(rm);
            rm.SS_CTRL .write(status, 32'h0,    UVM_FRONTDOOR);
            rm.INT_STAT.write(status, 32'h001F, UVM_FRONTDOOR);
            rm.INT_EN  .write(status, 32'h0,    UVM_FRONTDOOR);
            for (int i = 0; i < 8; i++) rm.RX_DATA.read(status, rdata, UVM_FRONTDOOR);
            rm.CTRL.write(status, 32'h0, UVM_FRONTDOOR);
            `uvm_info("INT_STAT", "=== INT_STAT complete ===", UVM_LOW)
        endtask
    endclass

    // =========================================================================
    // spi_tx_rx_fifo_seq  —  R9, R10, R15
    // UNCHANGED: RX_DATA volatile=1 → rdata used directly
    // =========================================================================
    class spi_tx_rx_fifo_seq extends spi_base_seq;
        `uvm_object_utils(spi_tx_rx_fifo_seq)

        logic [31:0] tx_data [8];

        function new(string name = "spi_tx_rx_fifo_seq");
            super.new(name);
        endfunction

        task body();
            spi_reg_block rm;
            get_model();
            rm = spi_model();
            `uvm_info("FIFO_SEQ", "=== TX/RX FIFO ===", UVM_LOW)

            // ── Safely fill the RX FIFO using EN toggling ─────────────
            rm.CLK_DIV.write(status, 32'h3,         UVM_FRONTDOOR);
            // 1. FREEZE CORE: EN=0 (but keep MSTR=1, LOOPBACK=1)
            rm.CTRL   .write(status, 32'h0000_0022, UVM_FRONTDOOR);
            rm.SS_CTRL.write(status, 32'h0000_0001, UVM_FRONTDOOR);
            
            // 2. Safely push 8 bytes without race conditions
            for (int i = 0; i < 8; i++) begin
                tx_data[i] = 32'hA0 + i;
                rm.TX_DATA.write(status, tx_data[i], UVM_FRONTDOOR);
            end

            // 3. UNFREEZE CORE: Let the hardware transfer all 8 bytes
            rm.CTRL.write(status, 32'h0000_0023, UVM_FRONTDOOR);
            wait_done(rm); 
            // At this point, TX is empty, and RX is 100% full.

            // ── Force and check RX_OVF ────────────────────────────────
            // 4. FREEZE again, push 1 more byte, UNFREEZE to trigger overflow
            rm.CTRL.write(status, 32'h0000_0022, UVM_FRONTDOOR);
            rm.TX_DATA.write(status, 32'hFF, UVM_FRONTDOOR);
            rm.CTRL.write(status, 32'h0000_0023, UVM_FRONTDOOR);
            wait_done(rm); 

            // 5. Check STATUS for RX_OVF (Bit 6) BEFORE reading RX_DATA
            rm.STATUS.read(status, rdata, UVM_FRONTDOOR);
            if (!rdata[6])
                `uvm_error("FIFO_SEQ", "FAIL: RX_OVF not set after 9th loopback byte")
            else
                `uvm_info("FIFO_SEQ", "PASS: RX_OVF set successfully", UVM_LOW)

            rm.SS_CTRL.write(status, 32'h0, UVM_FRONTDOOR);

            // R10: volatile=1 → compare rdata against tx_data directly
            for (int i = 0; i < 8; i++) begin
                rm.RX_DATA.read(status, rdata, UVM_FRONTDOOR);
                if (rdata[7:0] !== tx_data[i][7:0])
                    `uvm_error("FIFO_SEQ",
                        $sformatf("R10 FAIL: RX[%0d]=0x%02h exp=0x%02h",
                            i, rdata[7:0], tx_data[i][7:0]))
                else
                    `uvm_info("FIFO_SEQ",
                        $sformatf("R10 PASS: RX[%0d]=0x%02h", i, rdata[7:0]), UVM_LOW)
            end

            // R15: empty read = 0, no RX_OVF
            rm.RX_DATA.read(status, rdata, UVM_FRONTDOOR);
            if (rdata !== 32'h0)
                `uvm_error("FIFO_SEQ",
                    $sformatf("R15 FAIL: empty RX=0x%08h (exp 0)", rdata))
            else
                `uvm_info("FIFO_SEQ", "R15 PASS: empty RX=0", UVM_LOW)

            // STATUS volatile=1 → Use rdata directly, NEVER use mirror!
            rm.STATUS.read(status, rdata, UVM_FRONTDOOR);
            if (rdata[6])
                `uvm_error("FIFO_SEQ", "R15 FAIL: RX_OVF set by empty read")
            else
                `uvm_info("FIFO_SEQ", "R15 PASS: RX_OVF not set", UVM_LOW)

            rm.CTRL.write(status, 32'h0, UVM_FRONTDOOR);
            `uvm_info("FIFO_SEQ", "=== FIFO complete ===", UVM_LOW)
        endtask
    endclass

    // =========================================================================
    // spi_ctrl_en_flush_seq  —  R3
    // STATUS is volatile=1, so we strictly use PRDATA (rdata) for all checks.
    // =========================================================================
    class spi_ctrl_en_flush_seq extends spi_base_seq;
        `uvm_object_utils(spi_ctrl_en_flush_seq)

        function new(string name = "spi_ctrl_en_flush_seq");
            super.new(name);
        endfunction

        task body();
            spi_reg_block  rm;
            get_model();
            rm = spi_model();
            `uvm_info("EN_FLUSH", "=== R3: EN=0 flush ===", UVM_LOW)

            rm.CLK_DIV.write(status, 32'h3,         UVM_FRONTDOOR);
            rm.CTRL   .write(status, 32'h0000_0023, UVM_FRONTDOOR);
            rm.SS_CTRL.write(status, 32'h0000_0001, UVM_FRONTDOOR);
            
            // Push data into the active core
            rm.TX_DATA.write(status, 32'h11,        UVM_FRONTDOOR);
            rm.TX_DATA.write(status, 32'h22,        UVM_FRONTDOOR);
            rm.TX_DATA.write(status, 32'h33,        UVM_FRONTDOOR);

            // Abort the transfer and flush FIFOs
            rm.CTRL.write(status, 32'h0, UVM_FRONTDOOR);

            // Read live physical state
            rm.STATUS.read(status, rdata, UVM_FRONTDOOR);
            `SPI_CHK(status, "STATUS after EN=0")

            // Check physical hardware response directly
            if (!rdata[2])
                `uvm_error("EN_FLUSH", "R3 FAIL: TX_EMPTY not set after EN=0")
            else
                `uvm_info("EN_FLUSH", "R3 PASS: TX_EMPTY=1", UVM_LOW)
                
            if (!rdata[4])
                `uvm_error("EN_FLUSH", "R3 FAIL: RX_EMPTY not set after EN=0")
            else
                `uvm_info("EN_FLUSH", "R3 PASS: RX_EMPTY=1", UVM_LOW)
                
            if (rdata[0])
                `uvm_error("EN_FLUSH", "R3 FAIL: BUSY still set after EN=0")
            else
                `uvm_info("EN_FLUSH", "R3 PASS: BUSY=0", UVM_LOW)

            `uvm_info("EN_FLUSH", "=== EN flush complete ===", UVM_LOW)
        endtask
    endclass

    // =========================================================================
    // spi_main_transfer_seq  —  §8.1 happy path
    // =========================================================================
    class spi_main_transfer_seq extends spi_base_seq;
        `uvm_object_utils(spi_main_transfer_seq)

        function new(string name = "spi_main_transfer_seq");
            super.new(name);
        endfunction

        task body();
            spi_reg_block rm;
            get_model();
            rm = spi_model();
            `uvm_info("MAIN_XFER", "=== Main transfer ===", UVM_LOW)

            rm.CLK_DIV.write(status, 32'h3,    UVM_FRONTDOOR);
            rm.CTRL   .write(status, 32'h0023, UVM_FRONTDOOR);
            rm.SS_CTRL.write(status, 32'h0001, UVM_FRONTDOOR);
            rm.TX_DATA.write(status, 32'h00A5, UVM_FRONTDOOR);
            wait_done(rm);
            rm.SS_CTRL.write(status, 32'h0, UVM_FRONTDOOR);
            // volatile=1: use rdata directly
            rm.RX_DATA.read(status, rdata, UVM_FRONTDOOR);
            if (rdata[7:0] !== 8'hA5)
                `uvm_error("MAIN_XFER",
                    $sformatf("R19 FAIL: RX=0x%02h exp=0xA5", rdata[7:0]))
            else
                `uvm_info("MAIN_XFER", "R19 PASS: loopback 0xA5", UVM_LOW)

            rm.CTRL.write(status, 32'h0, UVM_FRONTDOOR);
            `uvm_info("MAIN_XFER", "=== Main transfer complete ===", UVM_LOW)
        endtask
    endclass

    // =========================================================================
    // spi_protocol_sweep_seq 
    //
    // Tests end-to-end physical bus protocol features. 
    // This sequence generates the APB stimulus. The actual verification 
    // happens passively in the spi_monitor and scoreboard, which observe 
    // the physical SCLK, MOSI, and MISO pins for correct waveform behavior.
    // =========================================================================
    class spi_protocol_sweep_seq extends spi_base_seq;
        `uvm_object_utils(spi_protocol_sweep_seq)

        function new(string name = "spi_protocol_sweep_seq");
            super.new(name);
        endfunction

        task body();
            spi_reg_block  rm;
            uvm_reg_data_t ctrl_val;
            uvm_reg_data_t tx_val;
            
            get_model();
            rm = spi_model();
            `uvm_info("PROTO_SWEEP", "=== Starting SPI Protocol Sweep ===", UVM_LOW)

            // Set a standard clock divider (SCLK = PCLK/8)
            rm.CLK_DIV.write(status, 32'h3, UVM_FRONTDOOR);

            // Sweep through all 4 SPI Modes (CPOL / CPHA)
            for (int mode = 0; mode < 4; mode++) begin
                // Sweep through MSB First (0) and LSB First (1)
                for (int lsb = 0; lsb < 2; lsb++) begin
                    // Sweep through Widths: 0=8-bit, 1=16-bit, 2=32-bit (3 is reserved)
                    for (int width = 0; width < 3; width++) begin
                        
                        // Construct the CTRL register dynamically
                        ctrl_val = 32'h0;
                        ctrl_val[0]   = 1'b1;       // EN
                        ctrl_val[1]   = 1'b1;       // MSTR
                        ctrl_val[3:2] = mode[1:0];  // MODE (0 to 3)
                        ctrl_val[4]   = lsb[0];     // LSB (0 or 1)
                        ctrl_val[5]   = 1'b1;       // LOOPBACK = 1 (to catch data in RX)
                        ctrl_val[7:6] = width[1:0]; // WIDTH (0 to 2)

                        // Assign a distinct payload based on the selected width
                        if (width == 0)      tx_val = 32'h0000_00A5; // 8-bit
                        else if (width == 1) tx_val = 32'h0000_BEEF; // 16-bit
                        else                 tx_val = 32'hDEAD_BEEF; // 32-bit

                        `uvm_info("PROTO_SWEEP", 
                            $sformatf("Testing: Mode=%0d, LSB=%0d, Width=%0d (CTRL=0x%02h)", 
                            mode, lsb, width, ctrl_val), UVM_LOW)

                        // 1. Apply configuration and assert Slave Select
                        rm.CTRL.write(status, ctrl_val, UVM_FRONTDOOR);
                        rm.SS_CTRL.write(status, 32'h0000_0001, UVM_FRONTDOOR);
                        
                        // 2. Transmit the payload
                        rm.TX_DATA.write(status, tx_val, UVM_FRONTDOOR);
                        
                        // 3. Wait for the SPI hardware to finish shifting the data
                        wait_done(rm);
                        
                        // 4. Flush the looped-back data from the RX FIFO
                        rm.RX_DATA.read(status, rdata, UVM_FRONTDOOR);
                        
                        // 5. Disable the core safely before the next loop iteration
                        rm.CTRL.write(status, 32'h0, UVM_FRONTDOOR);
                        rm.SS_CTRL.write(status, 32'h0, UVM_FRONTDOOR);
                    end
                end
            end

            `uvm_info("PROTO_SWEEP", "=== Protocol Sweep Complete ===", UVM_LOW)
        endtask
    endclass

    // =========================================================================
    // spi_backdoor_seq 
    // Demonstrates UVM_BACKDOOR vs peek/poke stealth mechanics
    // =========================================================================
    class spi_backdoor_seq extends spi_base_seq;
        `uvm_object_utils(spi_backdoor_seq)

        function new(string name = "spi_backdoor_seq");
            super.new(name);
        endfunction

        task body();
`ifdef BACKDOOR_ENABLE
            spi_reg_block  rm;
            uvm_reg_data_t bd_rd;
            uvm_reg_data_t mirror_val;
            
            get_model();
            rm = spi_model();
            `uvm_info("BACKDOOR", "=== Starting Backdoor & Peek/Poke Tests ===", UVM_LOW)

            // 1. Standard Backdoor Write (Updates Mirror)
            rm.CTRL.write(status, 32'h0023, UVM_BACKDOOR);
            rm.CTRL.read(status, bd_rd, UVM_BACKDOOR);
            
            if (rm.CTRL.get_mirrored_value() !== bd_rd)
                `uvm_error("BACKDOOR", "FAIL: UVM_BACKDOOR write did not update mirror!")
            else
                `uvm_info("BACKDOOR", "PASS: UVM_BACKDOOR synced with mirror", UVM_LOW)

            // 2. Frontdoor Read to confirm physical hardware actually changed
            rm.CTRL.read(status, rdata, UVM_FRONTDOOR);
            if (rdata !== bd_rd)
                `uvm_error("BACKDOOR", "FAIL: Frontdoor data doesn't match backdoor write!")

            // 3. The Poke/Peek Stealth Test (Bypasses Mirror)
            // Let's force a crazy value into CLK_DIV without UVM knowing
            rm.CLK_DIV.poke(status, 32'hDEAD_BEEF);
            
            // Read it back silently
            rm.CLK_DIV.peek(status, bd_rd);
            if (bd_rd !== 32'hDEAD_BEEF)
                `uvm_error("POKE", "FAIL: Poke did not reach the RTL!")
                
            // Prove the mirror is completely unaware of the Poke
            mirror_val = rm.CLK_DIV.get_mirrored_value();
            if (mirror_val == 32'hDEAD_BEEF)
                `uvm_error("POKE", "FAIL: Poke accidentally updated the mirror!")
            else
                `uvm_info("POKE", $sformatf("PASS: Stealth successful. RTL=0x%08h, Mirror=0x%08h", bd_rd, mirror_val), UVM_LOW)

            // Clean up using frontdoor
            rm.CTRL.write(status, 32'h0, UVM_FRONTDOOR);
            rm.CLK_DIV.write(status, 32'h0, UVM_FRONTDOOR);
            
            `uvm_info("BACKDOOR", "=== Backdoor Tests Complete ===", UVM_LOW)
`else
            `uvm_info("BACKDOOR", "Skipped — compile with +define+BACKDOOR_ENABLE", UVM_LOW)
`endif
        endtask
    endclass

endpackage