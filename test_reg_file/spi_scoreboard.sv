// =============================================================================
// spi_scoreboard_pkg.sv
//
// Receives spi_seq_item transactions from the spi_monitor analysis port.
// Each item represents one complete SPI word transfer (all WIDTH bits).
//
// Checks:
//   R6  — bit ordering: MSB-first or LSB-first matches CTRL.LSB_FIRST
//   R7  — transfer width: bit_count == 8 / 16 / 32 per CTRL.WIDTH
//   R19 — loopback: when CTRL.LOOPBACK=1, mosi_word must equal miso_word
//   R20 — SS_n was asserted during the transfer (some bit was low)
//
// TX word queue:
//   The APB scoreboard calls notify_tx_write(wdata) every time it sees
//   a TX_DATA write.  This feeds the expected MOSI queue so this scoreboard
//   can verify MOSI data matches what was pushed into the TX FIFO.
//
// MOSI word reconstruction:
//   The monitor always shifts MSB-first into mosi_word.
//   If LSB_FIRST=1, the scoreboard reverses the bits before comparing.
// =============================================================================
package spi_scoreboard_pkg;
    import spi_seq_item_pkg::*;
    import apb_seq_item_pkg::*; // NEW: Need the APB item definition
    import spi_reg_block_pkg::*;
    import uvm_pkg::*;
    `include "uvm_macros.svh"

    class spi_scoreboard extends uvm_scoreboard;
        `uvm_component_utils(spi_scoreboard)

        // ---------------------------------------------------------------------
        // Two Sets of Exports and FIFOs (One for SPI, One for APB)
        // ---------------------------------------------------------------------
        uvm_analysis_export #(spi_seq_item) spi_export;
        uvm_tlm_analysis_fifo #(spi_seq_item) spi_fifo;

        uvm_analysis_export #(apb_seq_item) apb_export;
        uvm_tlm_analysis_fifo #(apb_seq_item) apb_fifo;

        spi_reg_block reg_model;
        logic [31:0] tx_queue[$];

        int pass_count = 0;
        int fail_count = 0;

        function new(string name = "spi_scoreboard", uvm_component parent = null);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            spi_export = new("spi_export", this);
            spi_fifo   = new("spi_fifo",   this);
            
            apb_export = new("apb_export", this);
            apb_fifo   = new("apb_fifo",   this);
        endfunction

        function void connect_phase(uvm_phase phase);
            super.connect_phase(phase);
            spi_export.connect(spi_fifo.analysis_export);
            apb_export.connect(apb_fifo.analysis_export);
        endfunction

        // Called by apb_scoreboard whenever a TX_DATA write is observed
        function void notify_tx_write(logic [31:0] wdata);
            tx_queue.push_back(wdata);
            `uvm_info("SPI_SB",
                $sformatf("TX queue push: 0x%08h (depth=%0d)", wdata, tx_queue.size()),
                UVM_HIGH)
        endfunction

        // ── Reverse WIDTH bits of a 32-bit word ───────────────────────────
        function logic [31:0] reverse_bits(logic [31:0] word, int nbits);
            logic [31:0] rev = 32'h0;
            for (int i = 0; i < nbits; i++)
                rev[nbits-1-i] = word[i];
            return rev;
        endfunction

        // ── Grading-contract error line ────────────────────────────────────
        function void sb_error(string msg);
            `uvm_error("SPI_SCOREBOARD", msg)
            $display("[SCOREBOARD_ERROR] %s", msg);
            fail_count++;
        endfunction

        task run_phase(uvm_phase phase);
            super.run_phase(phase);
            
            // -----------------------------------------------------------------
            //  Run two parallel threads watching both buses forever
            // -----------------------------------------------------------------
            fork
                // Thread A: Watch the APB bus for TX_DATA writes
                forever begin
                    apb_seq_item apb_tr;
                    apb_fifo.get(apb_tr);
                    
                    // Check if it is a WRITE and the address matches the TX_DATA register
                    // (Assuming your TX_DATA register is at offset 0x08, change if different!)
                    if (apb_tr.PWRITE == 1'b1 && apb_tr.PADDR == 32'h0000_0008) begin
                        tx_queue.push_back(apb_tr.PWDATA);
                        `uvm_info("SPI_SB", $sformatf("TX queue push: 0x%08h (depth=%0d)", apb_tr.PWDATA, tx_queue.size()), UVM_HIGH)
                    end
                end

                // Thread B: Watch the SPI bus and check transfers
                forever begin
                    spi_seq_item spi_tr;
                    spi_fifo.get(spi_tr);
                    check_transfer(spi_tr);
                end
            join
        endtask

        function void check_transfer(spi_seq_item tr);
            // Read current CTRL mirror for expected configuration
            logic [1:0]  ctrl_width   = reg_model.CTRL.get_mirrored_value()[7:6];
            logic        ctrl_lsb     = reg_model.CTRL.get_mirrored_value()[4];
            logic        ctrl_loopback= reg_model.CTRL.get_mirrored_value()[5];
            int          exp_bits;
            logic [31:0] mask;
            logic [31:0] exp_mosi;
            logic [31:0] tx_word;

            // Derive expected bit count and mask from WIDTH
            case (ctrl_width)
                2'b00: begin exp_bits = 8;  mask = 32'h0000_00FF; end
                2'b01: begin exp_bits = 16; mask = 32'h0000_FFFF; end
                2'b10: begin exp_bits = 32; mask = 32'hFFFF_FFFF; end
                default: begin exp_bits = 8; mask = 32'h0000_00FF; end
            endcase

            // ── R7: bit count must match WIDTH ─────────────────────────────
            if (tr.bit_count !== exp_bits)
                sb_error($sformatf(
                    "R7 bit_count=%0d exp=%0d WIDTH=%02b | %s",
                    tr.bit_count, exp_bits, ctrl_width, tr.convert2string()));
            else
                pass_count++;

            // ── R20: SS_n must have been asserted during transfer ──────────
            if (&tr.SS_n)
                sb_error($sformatf(
                    "R20 SS_n=%04b — all high during transfer | %s",
                    tr.SS_n, tr.convert2string()));
            else
                pass_count++;

            // ── R19: loopback — MOSI must equal MISO ──────────────────────
            if (ctrl_loopback) begin
                if ((tr.mosi_word & mask) !== (tr.miso_word & mask))
                    sb_error($sformatf(
                        "R19 loopback MOSI=0x%08h != MISO=0x%08h mask=0x%08h | %s",
                        tr.mosi_word & mask, tr.miso_word & mask, mask,
                        tr.convert2string()));
                else
                    pass_count++;
            end

            // ── R6 + TX data: MOSI must match what was written to TX_DATA ──
            if (tx_queue.size() > 0) begin
                tx_word  = tx_queue.pop_front();
                exp_mosi = tx_word & mask;

                // Monitor always assembles MSB-first.
                // If LSB_FIRST=1 the DUT shifted LSB first, so the monitor's
                // accumulated word has the bits in reversed order.
                // Reverse exp_mosi to match the monitor's word.
                if (ctrl_lsb)
                    exp_mosi = reverse_bits(exp_mosi, exp_bits);

                if ((tr.mosi_word & mask) !== exp_mosi)
                    sb_error($sformatf(
                        "R6 MOSI=0x%08h exp=0x%08h LSB_FIRST=%0b | %s",
                        tr.mosi_word & mask, exp_mosi, ctrl_lsb,
                        tr.convert2string()));
                else
                    pass_count++;
            end else begin
                `uvm_warning("SPI_SB",
                    "Transfer observed but TX queue empty — cannot check R6")
            end
        endfunction

        function void report_phase(uvm_phase phase);
            super.report_phase(phase);
            `uvm_info("SPI_SB",
                $sformatf("PASS=%0d FAIL=%0d", pass_count, fail_count), UVM_NONE)
        endfunction
    endclass
endpackage