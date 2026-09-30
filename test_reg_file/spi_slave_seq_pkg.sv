// =============================================================================
// spi_slave_seq_pkg.sv
//
// Slave-side (spi_sqr) sequences for exercising the SPI master with a real,
// external-looking slave instead of internal loopback (CTRL.LOOPBACK=0).
//
// Contains:
//   spi_slave_response_seq    — reactive sequence, runs forever on spi_sqr,
//                                answers every transfer with a chosen word.
//   spi_slave_mode_transfer_seq — master-side (RAL) sequence, the loopback=0
//                                twin of spi_main_transfer_seq. Checks RX_DATA
//                                against whatever the slave sequence sent.
//   spi_full_duplex_vseq      — virtual sequence: forks the slave sequence
//                                on spi_sqr, then runs a master sequence
//                                (any spi_base_seq) to completion.
// =============================================================================
package spi_slave_seq_pkg;
    import uvm_pkg::*;
    import apb_config_obj_pkg::*;
    import spi_seq_item_pkg::*;
    import spi_sequencer_pkg::*;
    import spi_seq_pkg::*;
    import spi_reg_block_pkg::*;
    `include "uvm_macros.svh"

    // =========================================================================
    // spi_slave_response_seq
    //
    // Runs on spi_sqr for the life of the test (start it with fork/join_none).
    // Each pass through the loop:
    //   1. waits for the bus to be idle (SS_n all high),
    //   2. waits for a new transfer to start (some SS_n bit goes low),
    //   3. latches cfg_width/cfg_lsb_first ONCE, at transfer start — per R25,
    //      these fields are latched by the hardware at transfer start too, so
    //      the slave model has to follow the same discipline instead of
    //      re-sampling them mid-transfer,
    //   4. shifts response_word out bit-by-bit through the driver,
    //   5. waits for SS_n to fully deassert before looking for the next one.
    // =========================================================================
    class spi_slave_response_seq extends uvm_sequence #(spi_seq_item);
        `uvm_object_utils(spi_slave_response_seq)

        virtual spi_if spi_vif;

        // What this "slave" sends back. Defaults to a fixed, known value
        // rather than something random, so a master-side check sequence
        // (spi_slave_mode_transfer_seq below) has something deterministic to
        // compare against. Override before .start() if you need a different
        // value for a given test.
        rand bit [31:0] response_word = 32'h0000_00C3;

        function new(string name = "spi_slave_response_seq");
            super.new(name);
        endfunction

        task body();
            apb_config_obj cfg;
            int width_bits;

            if (!uvm_config_db #(apb_config_obj)::get(null, get_full_name(), "CFG", cfg))
                `uvm_fatal(get_full_name(), "CFG not found in config_db")
            spi_vif = cfg.spi_vif;

            forever begin
                // 1) Start from a fully-deasserted bus.
                wait (&spi_vif.ss_n_drive === 1'b1);
                // 2) Block until a transfer begins.
                wait (!(&spi_vif.ss_n_drive));

                // 3) Latch config once, at transfer start.
                case (spi_vif.cfg_width)
                    2'b00:   width_bits = 8;
                    2'b01:   width_bits = 16;
                    default: width_bits = 32; // 2'b10; 2'b11 is spec-undefined
                endcase

                `uvm_info("SPI_SLAVE", $sformatf(
                    "New transfer: width=%0d bits, lsb_first=%0b, responding 0x%0h",
                    width_bits, spi_vif.cfg_lsb_first, response_word), UVM_MEDIUM)

                // 4) Shift response_word out, one bit per driver item.
                for (int idx = 0; idx < width_bits; idx++) begin
                    spi_seq_item item = spi_seq_item::type_id::create(
                        $sformatf("slave_bit_%0d", idx));
                    start_item(item);
                    item.MISO = spi_vif.cfg_lsb_first
                                  ? response_word[idx]                 // LSB-first: bit 0 shifts first
                                  : response_word[width_bits-1-idx];   // MSB-first: top bit shifts first
                    item.first_bit = (idx == 0);
                    finish_item(item);
                end

                // 5) Don't re-trigger on the same still-asserted SS_n.
                wait (&spi_vif.ss_n_drive === 1'b1);
            end
        endtask
    endclass

    // =========================================================================
    // spi_slave_mode_transfer_seq — §8.1-style transfer, but LOOPBACK=0
    //
    // The loopback=0 counterpart to spi_main_transfer_seq: pushes one byte,
    // waits for completion, and checks RX_DATA against expected_rx — which
    // must be set (by the vseq, see below) to match the slave sequence's
    // response_word, since with a real slave the master no longer receives
    // its own TX byte back.
    // =========================================================================
    class spi_slave_mode_transfer_seq extends spi_base_seq;
        `uvm_object_utils(spi_slave_mode_transfer_seq)

        bit [7:0] expected_rx = 8'hC3; // must match spi_slave_response_seq.response_word[7:0]

        function new(string name = "spi_slave_mode_transfer_seq");
            super.new(name);
        endfunction

        task body();
            spi_reg_block rm;
            get_model();
            rm = spi_model();
            `uvm_info("SLAVE_XFER", "=== Real-slave transfer (LOOPBACK=0) ===", UVM_LOW)

            rm.CLK_DIV.write(status, 32'h3,    UVM_FRONTDOOR);
            rm.CTRL   .write(status, 32'h0003, UVM_FRONTDOOR); // EN=1 MSTR=1 mode0 8-bit LOOPBACK=0
            rm.SS_CTRL.write(status, 32'h0001, UVM_FRONTDOOR);
            rm.TX_DATA.write(status, 32'h0055, UVM_FRONTDOOR); // TX content is irrelevant to the slave model here
            wait_done(rm);
            rm.SS_CTRL.write(status, 32'h0, UVM_FRONTDOOR);

            rm.RX_DATA.read(status, rdata, UVM_FRONTDOOR);
            if (rdata[7:0] !== expected_rx)
                `uvm_error("SLAVE_XFER",
                    $sformatf("RX mismatch: got 0x%02h exp 0x%02h", rdata[7:0], expected_rx))
            else
                `uvm_info("SLAVE_XFER", "PASS: received slave's response word", UVM_LOW)

            rm.CTRL.write(status, 32'h0, UVM_FRONTDOOR);
        endtask
    endclass

    // =========================================================================
    // spi_full_duplex_vseq — virtual sequence
    //
    // Two sequencer handles, for two different reasons:
    //   apb_sqr — passed straight through to master_seq.start(), matching
    //             this project's existing convention of always giving an
    //             explicit sequencer to .start() (see apb_test_pkg.sv).
    //             Register accesses inside master_seq actually route through
    //             reg_model.apb_map (wired to apb_agt.sqr once in apb_env),
    //             so this handle mainly keeps the sequence tree/reporting
    //             correct — it doesn't change which sequencer the reg items
    //             travel over.
    //   spi_sqr — the handle that actually matters here: slave_seq is a
    //             plain uvm_sequence #(spi_seq_item), not RAL-backed, so it
    //             has no other way to reach spi_driver.
    // =========================================================================
    class spi_full_duplex_vseq extends uvm_sequence;
        `uvm_object_utils(spi_full_duplex_vseq)

        spi_sequencer       spi_sqr;    // set by the test before .start()
        uvm_sequencer_base  apb_sqr;    // set by the test before .start()
        spi_base_seq        master_seq; // set by the test before .start()

        function new(string name = "spi_full_duplex_vseq");
            super.new(name);
        endfunction

        task body();
            spi_slave_response_seq slave_seq;
            slave_seq = spi_slave_response_seq::type_id::create("slave_seq");

            fork
                slave_seq.start(spi_sqr);   // runs for the life of the test
            join_none

            master_seq.start(apb_sqr);      // drives via RAL; ends the vseq when done
        endtask
    endclass
endpackage