// =============================================================================
// spi_seq_pkg.sv
// =============================================================================
// WHAT IS uvm_reg_sequence?
// ─────────────────────────
// uvm_reg_sequence is a UVM base class for sequences that talk to the RAL.
// It gives you one important built-in field:
//
//   uvm_reg_block model;
//
// When you set   reg_model.apb_map.set_sequencer(sqr, adapter)   in the env,
// UVM links that sequencer to the map.  Any sequence that extends
// uvm_reg_sequence and calls  reg.write() / reg.read()  will automatically:
//   1. Ask the map which sequencer to use
//   2. Call adapter.reg2bus() to translate the RAL operation into a bus item
//   3. Put that item on the sequencer — the driver picks it up and drives pins
//   4. After the driver calls item_done(), call adapter.bus2reg() to translate
//      the response back and update the RAL mirror
//
// You never call start_item() / finish_item() yourself for register accesses.
// RAL generates an internal "register sequence" that does that for you.
// Your sequence just says what register to read or write and what data.
//
// WHY extends uvm_reg_sequence INSTEAD OF uvm_sequence?
// ──────────────────────────────────────────────────────
// You can extend uvm_sequence and still call reg.write() — it works.
// The benefit of uvm_reg_sequence is:
//   - It has the built-in  model  handle that you assign once in body()
//   - It provides helper methods like  write_reg(), read_reg()  if you need them
//   - It is the standard UVM idiom that tools and VIPs expect
//
// HOW TO GET THE MODEL IN body():
// ────────────────────────────────
// The model is NOT passed as a constructor argument (uvm_object has no args).
// It is fetched from the config_db where the test stored it:
//
//   apb_config_obj cfg;
//   uvm_config_db #(apb_config_obj)::get(null, get_full_name(), "CFG", cfg);
//   model = cfg.reg_model;    ← assigns the built-in handle
//
// After this, all reg.write()/read() calls inside the sequence go through
// the map's sequencer automatically.
// =============================================================================

`ifndef SPI_CHECK_STATUS
`define SPI_CHECK_STATUS(s, label) \
    if ((s) != UVM_IS_OK) \
        `uvm_error(get_full_name(), \
            $sformatf("[%s] RAL status = %s (expected UVM_IS_OK)", label, (s).name()))
`endif

package spi_seq_pkg;
    import uvm_pkg::*;
    import spi_regs_pkg::*;
    import spi_reg_block_pkg::*;
    import apb_config_obj_pkg::*;
    `include "uvm_macros.svh"

    // =========================================================================
    // spi_base_seq
    // ─────────────────────────────────────────────────────────────────────────
    // All sequences in this package extend this class.
    // It fetches the reg_model from the config_db once in body() and assigns
    // it to the built-in  model  handle from uvm_reg_sequence.
    // Sub-sequences just call  get_model()  and start using registers.
    // =========================================================================
    class spi_base_seq extends uvm_reg_sequence;
        `uvm_object_utils(spi_base_seq)

        uvm_status_e   status;
        uvm_reg_data_t rdata;

        function new(string name = "spi_base_seq");
            super.new(name);
        endfunction

        // Call this at the top of every sub-class body() to load the model
        task get_model();
            apb_config_obj cfg;
            if (!uvm_config_db #(apb_config_obj)::get(
                    null, get_full_name(), "CFG", cfg))
                `uvm_fatal(get_full_name(), "CFG not found in config_db")
            if (cfg.reg_model == null)
                `uvm_fatal(get_full_name(), "cfg.reg_model is null")
            // Assign to the built-in uvm_reg_sequence handle
            // After this, all reg.write/read calls use the map's sequencer
            model = cfg.reg_model;
        endtask

        // Convenience cast — returns the model as spi_reg_block
        function spi_reg_block spi_model();
            spi_reg_block m;
            if (!$cast(m, model))
                `uvm_fatal(get_full_name(), "model is not spi_reg_block")
            return m;
        endfunction
    endclass

    // =========================================================================
    // apb_reset_sequence
    // ─────────────────────────────────────────────────────────────────────────
    // Sends APB items with PRESETn=0 through the driver to assert reset on the
    // DUT, then deasserts and resets the RAL mirrors.
    //
    // WHY THIS SEQUENCE DRIVES RESET (not the test or the top module):
    //   The driver is the ONLY component that should touch interface signals.
    //   The test calling env.agt.drv.apb_vif.PRESETn directly breaks
    //   encapsulation — the test would need to know about the driver's
    //   internal virtual interface handle.  Instead the test calls:
    //     reset_seq.start(env.apb_agt.sqr)
    //   and the driver item handler detects PRESETn=0 and drives the pin.
    // =========================================================================
    class apb_reset_sequence extends spi_base_seq;
        `uvm_object_utils(apb_reset_sequence)

        // How many clock cycles to hold reset low (spec §7.1: min 2 cycles)
        int unsigned reset_cycles = 5;

        function new(string name = "apb_reset_sequence");
            super.new(name);
        endfunction

        task body();
            apb_seq_item tr;

            // The driver was written to handle PRESETn=0 items by driving
            // the bus idle and asserting PRESETn low for that cycle.
            // We send reset_cycles items, then one deassert item.

            // Note: we cannot use reg.write() here because the DUT is in
            // reset — we send raw apb_seq_items directly on the sequencer.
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

            // Deassert reset — one idle cycle
            tr = apb_seq_item::type_id::create("deassert_item");
            start_item(tr);
            tr.PRESETn = 1'b1;
            tr.PSEL    = 1'b0;
            tr.PENABLE = 1'b0;
            tr.PWRITE  = 1'b0;
            tr.PADDR   = 8'h0;
            tr.PWDATA  = 32'h0;
            finish_item(tr);

            // Now fetch the model and reset its mirrors to spec reset values
            get_model();
            model.reset("HARD");
            `uvm_info("RESET_SEQ",
                $sformatf("PRESETn deasserted after %0d cycles, RAL mirrors reset",
                    reset_cycles), UVM_LOW)
        endtask
    endclass

    // =========================================================================
    // spi_reg_reset_check_seq
    // ─────────────────────────────────────────────────────────────────────────
    // Requirement R2: all registers return their specified reset values after
    // PRESETn asserts.
    //
    // Reads every register via frontdoor and compares PRDATA against the
    // reset value defined in each uvm_reg_field.configure() call.
    // The RAL already knows the expected reset value — we use
    // get_reset("HARD") to retrieve it and compare.
    // =========================================================================
    class spi_reg_reset_check_seq extends spi_base_seq;
        `uvm_object_utils(spi_reg_reset_check_seq)

        function new(string name = "spi_reg_reset_check_seq");
            super.new(name);
        endfunction

        function void check_reset(string reg_name,
                                   uvm_reg_data_t got,
                                   uvm_reg_data_t exp,
                                   uvm_reg_data_t mask);
            if ((got & mask) !== (exp & mask))
                `uvm_error("RESET_CHK",
                    $sformatf("R2 FAIL  %-10s: got=0x%08h exp=0x%08h mask=0x%08h",
                        reg_name, got & mask, exp & mask, mask))
            else
                `uvm_info("RESET_CHK",
                    $sformatf("R2 PASS  %-10s: 0x%08h", reg_name, got & mask), UVM_LOW)
        endfunction

        task body();
            spi_reg_block rm;
            get_model();
            rm = spi_model();
            `uvm_info("RESET_CHK", "=== R2: Reset Value Check ===", UVM_LOW)

            // CTRL reset = 0x00
            rm.CTRL.read(status, rdata, UVM_FRONTDOOR);
            `SPI_CHECK_STATUS(status, "CTRL read")
            check_reset("CTRL", rdata, rm.CTRL.get_reset("HARD"), 32'hFF);

            // STATUS reset = 0x12  (RX_EMPTY[4]=1, TX_EMPTY[2]=1)
            rm.STATUS.read(status, rdata, UVM_FRONTDOOR);
            `SPI_CHECK_STATUS(status, "STATUS read")
            check_reset("STATUS", rdata, 32'h0000_0012, 32'h7F);

            // TX_DATA: WO — reads return 0 (no reset check needed, just verify 0)
            rm.TX_DATA.read(status, rdata, UVM_FRONTDOOR);
            `SPI_CHECK_STATUS(status, "TX_DATA read")
            check_reset("TX_DATA", rdata, 32'h0, 32'hFFFF_FFFF);

            // RX_DATA: RO FIFO — reads 0 when empty
            rm.RX_DATA.read(status, rdata, UVM_FRONTDOOR);
            `SPI_CHECK_STATUS(status, "RX_DATA read")
            check_reset("RX_DATA", rdata, 32'h0, 32'hFFFF_FFFF);

            // CLK_DIV reset = 0x0000
            rm.CLK_DIV.read(status, rdata, UVM_FRONTDOOR);
            `SPI_CHECK_STATUS(status, "CLK_DIV read")
            check_reset("CLK_DIV", rdata, rm.CLK_DIV.get_reset("HARD"), 32'hFFFF);

            // SS_CTRL reset = 0x00
            rm.SS_CTRL.read(status, rdata, UVM_FRONTDOOR);
            `SPI_CHECK_STATUS(status, "SS_CTRL read")
            check_reset("SS_CTRL", rdata, rm.SS_CTRL.get_reset("HARD"), 32'hFF);

            // INT_EN reset = 0x00
            rm.INT_EN.read(status, rdata, UVM_FRONTDOOR);
            `SPI_CHECK_STATUS(status, "INT_EN read")
            check_reset("INT_EN", rdata, rm.INT_EN.get_reset("HARD"), 32'h1F);

            // INT_STAT reset = 0x00
            rm.INT_STAT.read(status, rdata, UVM_FRONTDOOR);
            `SPI_CHECK_STATUS(status, "INT_STAT read")
            check_reset("INT_STAT", rdata, rm.INT_STAT.get_reset("HARD"), 32'h1F);

            // DELAY reset = 0x00
            rm.DELAY.read(status, rdata, UVM_FRONTDOOR);
            `SPI_CHECK_STATUS(status, "DELAY read")
            check_reset("DELAY", rdata, rm.DELAY.get_reset("HARD"), 32'hFF);

            `uvm_info("RESET_CHK", "=== R2 check complete ===", UVM_LOW)
        endtask
    endclass

    // =========================================================================
    // spi_rw_readback_seq
    // ─────────────────────────────────────────────────────────────────────────
    // Requirement R1: APB reads and writes to all R/W registers return exactly
    // the last written value (masked by the RO bits).
    //
    // Pattern for each R/W register:
    //   1. write(all_ones)  → read back  → check == all_ones & writable_mask
    //   2. write(all_zeros) → read back  → check == 0
    //   3. write(walking_1) → read back  → check each bit toggles correctly
    //
    // The RAL mirror is checked against PRDATA by the scoreboard.
    // Here we explicitly compare inside the sequence as a second layer of
    // checking — belt and braces.
    // =========================================================================
    class spi_rw_readback_seq extends spi_base_seq;
        `uvm_object_utils(spi_rw_readback_seq)

        function new(string name = "spi_rw_readback_seq");
            super.new(name);
        endfunction

        // Write wdata, read back, check (got & mask) == (wdata & mask)
        // Also checks that get_mirrored_value() matches the readback (R1)
        task write_read_check(uvm_reg    reg_h,
                               string     reg_name,
                               uvm_reg_data_t wdata,
                               uvm_reg_data_t mask);
            uvm_reg_data_t rd;
            uvm_reg_data_t mirror_val;

            reg_h.write(status, wdata, UVM_FRONTDOOR);
            `SPI_CHECK_STATUS(status, $sformatf("%s write", reg_name))

            reg_h.read(status, rd, UVM_FRONTDOOR);
            `SPI_CHECK_STATUS(status, $sformatf("%s read", reg_name))

            // Compare DUT readback
            if ((rd & mask) !== (wdata & mask))
                `uvm_error("RW_READBACK",
                    $sformatf("R1 FAIL  %-10s: got=0x%08h exp=0x%08h mask=0x%08h",
                        reg_name, rd & mask, wdata & mask, mask))
            else
                `uvm_info("RW_READBACK",
                    $sformatf("R1 PASS  %-10s write=0x%08h readback=0x%08h",
                        reg_name, wdata & mask, rd & mask), UVM_LOW)

            // Compare mirror — predictor must have kept it in sync
            mirror_val = reg_h.get_mirrored_value();
            if ((mirror_val & mask) !== (wdata & mask))
                `uvm_error("RW_READBACK",
                    $sformatf("MIRROR MISMATCH  %-10s: mirror=0x%08h exp=0x%08h",
                        reg_name, mirror_val & mask, wdata & mask))
            else
                `uvm_info("RW_READBACK",
                    $sformatf("MIRROR OK  %-10s: 0x%08h", reg_name, mirror_val & mask), UVM_HIGH)
        endtask

        task body();
            spi_reg_block rm;
            get_model();
            rm = spi_model();
            `uvm_info("RW_READBACK", "=== R1: R/W Register Readback ===", UVM_LOW)

            // ── CTRL  (writable bits [7:0] = 0xFF, but [7:6]=WIDTH=11 reserved) ──
            // Valid WIDTH values are 00/01/10 only; use 0xBF to avoid WIDTH=11
            write_read_check(rm.CTRL,    "CTRL",    32'h0000_00BF, 32'hFF);
            write_read_check(rm.CTRL,    "CTRL",    32'h0000_0000, 32'hFF);
            // Walking 1 through CTRL writable bits
            for (int i = 0; i < 8; i++) begin
                if (i inside {6,7}) continue; // skip WIDTH=11 (reserved)
                write_read_check(rm.CTRL, $sformatf("CTRL[%0d]",i),
                                 32'(1 << i), 32'hFF);
            end

            // ── CLK_DIV  (writable bits [15:0]) ──────────────────────────
            write_read_check(rm.CLK_DIV, "CLK_DIV", 32'h0000_FFFF, 32'hFFFF);
            write_read_check(rm.CLK_DIV, "CLK_DIV", 32'h0000_0000, 32'hFFFF);
            write_read_check(rm.CLK_DIV, "CLK_DIV", 32'h0000_A5A5, 32'hFFFF);
            write_read_check(rm.CLK_DIV, "CLK_DIV", 32'h0000_5A5A, 32'hFFFF);
            // Corner: DIV=0 (SCLK=PCLK/2, R24)
            write_read_check(rm.CLK_DIV, "CLK_DIV_0",   32'h0000_0000, 32'hFFFF);
            // Corner: DIV=65535
            write_read_check(rm.CLK_DIV, "CLK_DIV_MAX", 32'h0000_FFFF, 32'hFFFF);

            // ── SS_CTRL  (writable bits [7:0]: [7:4]=SS_VAL [3:0]=SS_EN) ─
            write_read_check(rm.SS_CTRL, "SS_CTRL", 32'h0000_00FF, 32'hFF);
            write_read_check(rm.SS_CTRL, "SS_CTRL", 32'h0000_0000, 32'hFF);
            write_read_check(rm.SS_CTRL, "SS_CTRL", 32'h0000_00F0, 32'hFF); // SS_VAL only
            write_read_check(rm.SS_CTRL, "SS_CTRL", 32'h0000_000F, 32'hFF); // SS_EN only
            // Each SS independently
            for (int i = 0; i < 4; i++)
                write_read_check(rm.SS_CTRL, $sformatf("SS_CTRL_ss%0d",i),
                                 32'(1 << i), 32'hFF);

            // ── INT_EN  (writable bits [4:0]) ─────────────────────────────
            write_read_check(rm.INT_EN, "INT_EN", 32'h0000_001F, 32'h1F);
            write_read_check(rm.INT_EN, "INT_EN", 32'h0000_0000, 32'h1F);
            // Each interrupt enable independently
            for (int i = 0; i < 5; i++)
                write_read_check(rm.INT_EN, $sformatf("INT_EN[%0d]",i),
                                 32'(1 << i), 32'h1F);

            // ── DELAY  (writable bits [7:0]) ──────────────────────────────
            write_read_check(rm.DELAY, "DELAY", 32'h0000_00FF, 32'hFF);
            write_read_check(rm.DELAY, "DELAY", 32'h0000_0000, 32'hFF);
            write_read_check(rm.DELAY, "DELAY", 32'h0000_0001, 32'hFF); // min non-zero
            write_read_check(rm.DELAY, "DELAY", 32'h0000_0080, 32'hFF); // >= 128

            // ── Restore safe state ─────────────────────────────────────────
            rm.CTRL   .write(status, 32'h0, UVM_FRONTDOOR);
            rm.SS_CTRL.write(status, 32'h0, UVM_FRONTDOOR);
            rm.INT_EN .write(status, 32'h0, UVM_FRONTDOOR);
            rm.DELAY  .write(status, 32'h0, UVM_FRONTDOOR);
            rm.CLK_DIV.write(status, 32'h0, UVM_FRONTDOOR);

            `uvm_info("RW_READBACK", "=== R1 check complete ===", UVM_LOW)
        endtask
    endclass

    // =========================================================================
    // spi_status_check_seq
    // ─────────────────────────────────────────────────────────────────────────
    // Tests STATUS register (RO, volatile, R2 reset + R11/R12 FIFO flags).
    //
    // Cannot use write_read_check because STATUS is read-only.
    // Instead we verify:
    //   - After reset: STATUS == 0x12 (TX_EMPTY=1, RX_EMPTY=1)
    //   - After pushing 8 words: TX_FULL=1
    //   - After completing transfers: BUSY=0, TX_EMPTY=1
    //   - RO bits: write to STATUS address must not change its value
    // =========================================================================
    class spi_status_check_seq extends spi_base_seq;
        `uvm_object_utils(spi_status_check_seq)

        function new(string name = "spi_status_check_seq");
            super.new(name);
        endfunction

        task body();
            spi_reg_block rm;
            get_model();
            rm = spi_model();
            `uvm_info("STATUS_CHK", "=== STATUS register checks ===", UVM_LOW)

            // Step 1: verify reset value (R2)
            rm.STATUS.read(status, rdata, UVM_FRONTDOOR);
            if (rdata[4] !== 1'b1 || rdata[2] !== 1'b1)
                `uvm_error("STATUS_CHK",
                    $sformatf("R2 FAIL: STATUS after reset=0x%08h exp RX_EMPTY=1 TX_EMPTY=1", rdata))
            else
                `uvm_info("STATUS_CHK", "R2 PASS: STATUS reset = 0x12", UVM_LOW)

            // Step 2: enable DUT and push 8 words, verify TX_FULL (R11)
            rm.CLK_DIV.write(status, 32'h3, UVM_FRONTDOOR);
            rm.CTRL   .write(status, 32'h0000_0023, UVM_FRONTDOOR); // EN=1 MSTR=1 LOOPBACK
            rm.SS_CTRL.write(status, 32'h0000_0001, UVM_FRONTDOOR);
            for (int i = 0; i < 8; i++)
                rm.TX_DATA.write(status, 32'hA0 + i, UVM_FRONTDOOR);
            rm.STATUS.read(status, rdata, UVM_FRONTDOOR);
            if (!rdata[1])
                `uvm_error("STATUS_CHK", "R11 FAIL: TX_FULL not set after 8 pushes")
            else
                `uvm_info("STATUS_CHK", "R11 PASS: TX_FULL set after 8 pushes", UVM_LOW)

            // Step 3: wait for transfers, verify TX_EMPTY and BUSY=0 (R7)
            do begin
                rm.STATUS.read(status, rdata, UVM_FRONTDOOR);
            end while (rdata[0] || !rdata[2]);
            `uvm_info("STATUS_CHK", "R7 PASS: BUSY=0 and TX_EMPTY=1 after transfers", UVM_LOW)

            // Step 4: RX_FULL after 8 transfers (R12)
            rm.STATUS.read(status, rdata, UVM_FRONTDOOR);
            if (!rdata[3])
                `uvm_error("STATUS_CHK", "R12 FAIL: RX_FULL not set after 8 loopback transfers")
            else
                `uvm_info("STATUS_CHK", "R12 PASS: RX_FULL set", UVM_LOW)

            // Drain and clean up
            rm.SS_CTRL.write(status, 32'h0, UVM_FRONTDOOR);
            for (int i = 0; i < 8; i++)
                rm.RX_DATA.read(status, rdata, UVM_FRONTDOOR);
            rm.CTRL.write(status, 32'h0, UVM_FRONTDOOR);

            `uvm_info("STATUS_CHK", "=== STATUS checks complete ===", UVM_LOW)
        endtask
    endclass

    // =========================================================================
    // spi_int_stat_seq
    // ─────────────────────────────────────────────────────────────────────────
    // Requirement R17: INT_STAT is W1C
    //   - Writing 1 to a bit clears it
    //   - Writing 0 has no effect
    //
    // Requirement R16: IRQ == |(INT_STAT & INT_EN)
    //   - Verified by scoreboard every cycle; here we create the conditions
    //
    // Requirement R18: W1C race — tested structurally here but timing is
    //   verified by SVA assertions in the RTL bind file
    // =========================================================================
    class spi_int_stat_seq extends spi_base_seq;
        `uvm_object_utils(spi_int_stat_seq)

        function new(string name = "spi_int_stat_seq");
            super.new(name);
        endfunction

        task body();
            spi_reg_block rm;
            uvm_reg_data_t stat_before, stat_after;
            get_model();
            rm = spi_model();
            `uvm_info("INT_STAT", "=== INT_STAT / INT_EN checks ===", UVM_LOW)

            // ── Setup: enable everything, enable all interrupts ────────────
            rm.CLK_DIV.write(status, 32'h3,          UVM_FRONTDOOR);
            rm.CTRL   .write(status, 32'h0000_0023,  UVM_FRONTDOOR); // EN=1 MSTR=1 LOOPBACK
            rm.INT_EN .write(status, 32'h0000_001F,  UVM_FRONTDOOR); // all 5 enabled
            rm.SS_CTRL.write(status, 32'h0000_0001,  UVM_FRONTDOOR);

            // Clear any stale bits first
            rm.INT_STAT.write(status, 32'h0000_001F, UVM_FRONTDOOR);

            // ── Generate TRANSFER_DONE (bit 4) ────────────────────────────
            rm.TX_DATA.write(status, 32'h55, UVM_FRONTDOOR);
            do begin
                rm.STATUS.read(status, rdata, UVM_FRONTDOOR);
            end while (rdata[0] || !rdata[2]);
            rm.INT_STAT.read(status, stat_before, UVM_FRONTDOOR);
            if (!stat_before[4])
                `uvm_error("INT_STAT", "FAIL: TRANSFER_DONE not set in INT_STAT")
            else
                `uvm_info("INT_STAT", "PASS: TRANSFER_DONE bit set", UVM_LOW)

            // ── R17: W1C — write 1 clears, write 0 has no effect ──────────
            // First write 0 to bit[4] — must stay set
            rm.INT_STAT.write(status, 32'h0000_0000, UVM_FRONTDOOR); // all zeros
            rm.INT_STAT.read (status, stat_after,    UVM_FRONTDOOR);
            if (!stat_after[4])
                `uvm_error("INT_STAT", "R17 FAIL: write-0 cleared TRANSFER_DONE (should have no effect)")
            else
                `uvm_info("INT_STAT", "R17 PASS: write-0 has no effect", UVM_LOW)

            // Now write 1 to bit[4] — must clear
            rm.INT_STAT.write(status, 32'h0000_0010, UVM_FRONTDOOR); // bit[4]=1
            rm.INT_STAT.read (status, stat_after,    UVM_FRONTDOOR);
            if (stat_after[4])
                `uvm_error("INT_STAT", "R17 FAIL: W1C did not clear TRANSFER_DONE")
            else
                `uvm_info("INT_STAT", "R17 PASS: TRANSFER_DONE cleared by W1C", UVM_LOW)

            // ── R16: masked event — INT_STAT set but IRQ=0 ────────────────
            // Disable all interrupts
            rm.INT_EN .write(status, 32'h0000_0000, UVM_FRONTDOOR);
            rm.INT_STAT.write(status, 32'h001F,      UVM_FRONTDOOR); // clear all
            // Do a transfer — TRANSFER_DONE will fire
            rm.TX_DATA.write(status, 32'hAA, UVM_FRONTDOOR);
            do begin
                rm.STATUS.read(status, rdata, UVM_FRONTDOOR);
            end while (rdata[0] || !rdata[2]);
            // INT_STAT should be set even though INT_EN=0 (R16)
            rm.INT_STAT.read(status, rdata, UVM_FRONTDOOR);
            if (!rdata[4])
                `uvm_error("INT_STAT",
                    "R16 FAIL: INT_STAT not set when event fires with INT_EN=0")
            else
                `uvm_info("INT_STAT",
                    "R16 PASS: INT_STAT[DONE]=1 even with INT_EN=0 (IRQ=0 checked by SB)", UVM_LOW)

            // ── TX_OVF interrupt (bit 2, R13) ─────────────────────────────
            rm.INT_EN  .write(status, 32'h001F, UVM_FRONTDOOR); // re-enable all
            rm.INT_STAT.write(status, 32'h001F, UVM_FRONTDOOR); // clear
            // Fill TX FIFO completely (8 words already transferred, fifo empty)
            for (int i = 0; i < 8; i++)
                rm.TX_DATA.write(status, 32'hCC, UVM_FRONTDOOR);
            // Overflow — one more write
            rm.TX_DATA.write(status, 32'hDD, UVM_FRONTDOOR);
            rm.INT_STAT.read(status, rdata, UVM_FRONTDOOR);
            if (!rdata[2])
                `uvm_error("INT_STAT", "R13 FAIL: TX_OVF not set in INT_STAT")
            else
                `uvm_info("INT_STAT", "R13 PASS: TX_OVF set", UVM_LOW)

            // Wait for all transfers to complete and clean up
            do begin
                rm.STATUS.read(status, rdata, UVM_FRONTDOOR);
            end while (rdata[0] || !rdata[2]);
            rm.SS_CTRL .write(status, 32'h0,    UVM_FRONTDOOR);
            rm.INT_STAT.write(status, 32'h001F, UVM_FRONTDOOR); // clear all
            rm.INT_EN  .write(status, 32'h0,    UVM_FRONTDOOR);
            for (int i = 0; i < 8; i++)
                rm.RX_DATA.read(status, rdata, UVM_FRONTDOOR);
            rm.CTRL.write(status, 32'h0, UVM_FRONTDOOR);

            `uvm_info("INT_STAT", "=== INT_STAT checks complete ===", UVM_LOW)
        endtask
    endclass

    // =========================================================================
    // spi_tx_rx_fifo_seq
    // ─────────────────────────────────────────────────────────────────────────
    // Covers TX_DATA and RX_DATA register accesses:
    //   R9:  TX FIFO push in FIFO order
    //   R10: RX FIFO pop in FIFO order
    //   R13: TX overflow discards write, sets TX_OVF
    //   R15: RX read while empty returns 0, no RX_OVF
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
            `uvm_info("FIFO_SEQ", "=== TX/RX FIFO sequence ===", UVM_LOW)

            // Setup: 8-bit loopback
            rm.CLK_DIV.write(status, 32'h3,         UVM_FRONTDOOR);
            rm.CTRL   .write(status, 32'h0000_0023, UVM_FRONTDOOR);
            rm.SS_CTRL.write(status, 32'h0000_0001, UVM_FRONTDOOR);

            // Push 8 unique values (R9)
            for (int i = 0; i < 8; i++) begin
                tx_data[i] = 32'hA0 + i;
                rm.TX_DATA.write(status, tx_data[i], UVM_FRONTDOOR);
            end

            // Wait for all 8 to transfer
            do begin
                rm.STATUS.read(status, rdata, UVM_FRONTDOOR);
            end while (rdata[0] || !rdata[2]);
            rm.SS_CTRL.write(status, 32'h0, UVM_FRONTDOOR);

            // Pop all 8 from RX FIFO in order (R10)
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

            // R15: read from empty RX — must return 0, no RX_OVF
            rm.RX_DATA.read(status, rdata, UVM_FRONTDOOR);
            if (rdata !== 32'h0)
                `uvm_error("FIFO_SEQ",
                    $sformatf("R15 FAIL: empty RX read returned 0x%08h", rdata))
            else
                `uvm_info("FIFO_SEQ", "R15 PASS: empty RX read = 0", UVM_LOW)
            rm.STATUS.read(status, rdata, UVM_FRONTDOOR);
            if (rdata[6])
                `uvm_error("FIFO_SEQ", "R15 FAIL: RX_OVF set by empty read")
            else
                `uvm_info("FIFO_SEQ", "R15 PASS: RX_OVF not set by empty read", UVM_LOW)

            rm.CTRL.write(status, 32'h0, UVM_FRONTDOOR);
            `uvm_info("FIFO_SEQ", "=== FIFO sequence complete ===", UVM_LOW)
        endtask
    endclass

    // =========================================================================
    // spi_ctrl_en_flush_seq
    // ─────────────────────────────────────────────────────────────────────────
    // Requirement R3: CTRL.EN=0 holds shifter and FIFOs in reset;
    //   SCLK stays at CPOL idle; SS_n forced high regardless of SS_CTRL.
    // =========================================================================
    class spi_ctrl_en_flush_seq extends spi_base_seq;
        `uvm_object_utils(spi_ctrl_en_flush_seq)

        function new(string name = "spi_ctrl_en_flush_seq");
            super.new(name);
        endfunction

        task body();
            spi_reg_block rm;
            get_model();
            rm = spi_model();
            `uvm_info("EN_FLUSH", "=== R3: EN=0 flush check ===", UVM_LOW)

            // Enable, push 3 words
            rm.CLK_DIV.write(status, 32'h3,         UVM_FRONTDOOR);
            rm.CTRL   .write(status, 32'h0000_0023, UVM_FRONTDOOR);
            rm.SS_CTRL.write(status, 32'h0000_0001, UVM_FRONTDOOR);
            rm.TX_DATA.write(status, 32'h11,        UVM_FRONTDOOR);
            rm.TX_DATA.write(status, 32'h22,        UVM_FRONTDOOR);
            rm.TX_DATA.write(status, 32'h33,        UVM_FRONTDOOR);

            // Disable EN — FIFOs must flush immediately (R3)
            rm.CTRL.write(status, 32'h0, UVM_FRONTDOOR);

            rm.STATUS.read(status, rdata, UVM_FRONTDOOR);
            if (!rdata[2])
                `uvm_error("EN_FLUSH", "R3 FAIL: TX_EMPTY not set after EN=0")
            else
                `uvm_info("EN_FLUSH", "R3 PASS: TX_EMPTY set after EN=0", UVM_LOW)
            if (!rdata[4])
                `uvm_error("EN_FLUSH", "R3 FAIL: RX_EMPTY not set after EN=0")
            else
                `uvm_info("EN_FLUSH", "R3 PASS: RX_EMPTY set after EN=0", UVM_LOW)
            if (rdata[0])
                `uvm_error("EN_FLUSH", "R3 FAIL: BUSY still set after EN=0")
            else
                `uvm_info("EN_FLUSH", "R3 PASS: BUSY=0 after EN=0", UVM_LOW)

            `uvm_info("EN_FLUSH", "=== EN flush check complete ===", UVM_LOW)
        endtask
    endclass

    // =========================================================================
    // spi_main_transfer_seq
    // ─────────────────────────────────────────────────────────────────────────
    // Full 8-bit loopback transfer matching spec §8.1 programmer's sequence.
    // This is the "happy path" — used by the main test.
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
            `uvm_info("MAIN_XFER", "=== Main transfer sequence (spec §8.1) ===", UVM_LOW)

            rm.CLK_DIV.write(status, 32'h0000_0003, UVM_FRONTDOOR); // SCLK=PCLK/8
            rm.CTRL   .write(status, 32'h0000_0023, UVM_FRONTDOOR); // EN,MSTR,LOOPBACK,8b,mode0
            rm.SS_CTRL.write(status, 32'h0000_0001, UVM_FRONTDOOR); // SS0 asserted low
            rm.TX_DATA.write(status, 32'h0000_00A5, UVM_FRONTDOOR); // push 0xA5

            // Poll until done (R7)
            do begin
                rm.STATUS.read(status, rdata, UVM_FRONTDOOR);
            end while (rdata[0] || !rdata[2]);

            rm.SS_CTRL.write(status, 32'h0,         UVM_FRONTDOOR); // deassert SS
            rm.RX_DATA.read (status, rdata,          UVM_FRONTDOOR); // pop received byte

            // In loopback mode RX must equal TX (R19)
            if (rdata[7:0] !== 8'hA5)
                `uvm_error("MAIN_XFER",
                    $sformatf("R19 FAIL: RX=0x%02h exp=0xA5", rdata[7:0]))
            else
                `uvm_info("MAIN_XFER",
                    $sformatf("R19 PASS: loopback RX=0x%02h", rdata[7:0]), UVM_LOW)

            // Show mirror matches DUT
            `uvm_info("MAIN_XFER",
                $sformatf("CTRL mirror = 0x%08h", rm.CTRL.get_mirrored_value()), UVM_LOW)

            rm.CTRL.write(status, 32'h0, UVM_FRONTDOOR);
            `uvm_info("MAIN_XFER", "=== Main transfer complete ===", UVM_LOW)
        endtask
    endclass

    // =========================================================================
    // BACKDOOR ACCESS — all lines commented out, uncomment to enable
    // ─────────────────────────────────────────────────────────────────────────
    // Backdoor access reads/writes the DUT register storage directly by
    // hierarchical path, without going through the APB bus.
    //
    // WHY USE IT:
    //   - Instantly initialise a register without burning simulation cycles
    //   - Verify a register was written without triggering bus activity
    //   - Inject faults into registers for negative testing
    //
    // HOW IT WORKS:
    //   The reg_block has  add_hdl_path()  calls that map each register
    //   to its RTL path.  When you call  reg.write(..., UVM_BACKDOOR),
    //   UVM uses $deposit() / force to write directly to that path.
    //   For reads it uses $sampled() / hierarchical reference.
    //
    // TO ENABLE:
    //   1. Uncomment the add_hdl_path_slice calls in spi_reg_block.build()
    //   2. Uncomment the body() task below
    //   3. Add +define+BACKDOOR_ENABLE to your compile command
    // =========================================================================
    class spi_backdoor_seq extends spi_base_seq;
        `uvm_object_utils(spi_backdoor_seq)

        function new(string name = "spi_backdoor_seq");
            super.new(name);
        endfunction

        task body();
`ifdef BACKDOOR_ENABLE
            spi_reg_block rm;
            uvm_reg_data_t bd_rdata;
            get_model();
            rm = spi_model();
            `uvm_info("BACKDOOR", "=== Backdoor access sequence ===", UVM_LOW)

             // ── Backdoor write to CTRL ──────────────────────────────────
            // rm.CTRL.write(status, 32'h0000_0023, UVM_BACKDOOR);
            // `SPI_CHECK_STATUS(status, "CTRL backdoor write")

            // // ── Backdoor read from CTRL ─────────────────────────────────
            // rm.CTRL.read(status, bd_rdata, UVM_BACKDOOR);
            // `SPI_CHECK_STATUS(status, "CTRL backdoor read")
            // `uvm_info("BACKDOOR",
            //     $sformatf("CTRL backdoor read = 0x%08h", bd_rdata), UVM_LOW)

            //  ── Compare backdoor vs frontdoor ───────────────────────────
            // rm.CTRL.read(status, rdata, UVM_FRONTDOOR);
            // if (rdata !== bd_rdata)
            //     `uvm_error("BACKDOOR",
            //         $sformatf("MISMATCH: frontdoor=0x%08h backdoor=0x%08h",
            //             rdata, bd_rdata))
            // else
            //     `uvm_info("BACKDOOR", "PASS: frontdoor == backdoor", UVM_LOW)

            //  ── Backdoor write to CLK_DIV ───────────────────────────────
            // rm.CLK_DIV.write(status, 32'h0000_00FF, UVM_BACKDOOR);

            //  ── Backdoor read STATUS (volatile) ─────────────────────────
            // Useful because a frontdoor read of STATUS has no side-effects
            // but backdoor is zero-time
            // rm.STATUS.read(status, bd_rdata, UVM_BACKDOOR);
            // `uvm_info("BACKDOOR",
            //     $sformatf("STATUS backdoor = 0x%08h", bd_rdata), UVM_LOW)

            `uvm_info("BACKDOOR", "=== Backdoor sequence complete ===", UVM_LOW)
`else
            `uvm_info("BACKDOOR",
                "Backdoor sequence skipped — compile with +define+BACKDOOR_ENABLE", UVM_LOW)
`endif
        endtask
    endclass

endpackage

// The macro is defined outside the package so it is visible to any file
// that includes this package's file
`ifndef SPI_CHECK_STATUS
`define SPI_CHECK_STATUS(s, label) \
    if ((s) != UVM_IS_OK) \
        `uvm_error("SPI_SEQ", \
            $sformatf("[%s] RAL status = %s", label, (s).name()))
`endif