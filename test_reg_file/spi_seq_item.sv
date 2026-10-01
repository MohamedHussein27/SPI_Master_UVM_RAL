package spi_seq_item_pkg;
    import uvm_pkg::*;
    `include "uvm_macros.svh"

    class spi_seq_item extends uvm_sequence_item;
        `uvm_object_utils(spi_seq_item)

        // ── Stimulus (driven by spi_driver — MISO only) ───────────────────
        rand logic MISO;
        // Set by the driving sequence (not randomized): true only for the
        // first bit of a transfer. Needed because CPHA=0 modes launch their
        // first bit at SS_n assertion, before any SCLK edge — the driver
        // can't infer "first bit" from the pin state alone.
        bit first_bit;

        // ── Observed complete word (assembled by spi_monitor) ─────────────
        logic [31:0] mosi_word;       // assembled from MOSI bits MSB-first
        logic [31:0] miso_word;       // assembled from MISO bits MSB-first
        int          bit_count;       // how many bits were in this transfer
        logic [3:0]  SS_n;            // SS_n state during transfer
        logic [1:0]  observed_mode;   // {CPOL,CPHA} inferred from SCLK idle
        logic        lsb_first;       // captured from cfg_lsb_first at start
        logic [1:0]  width;           // captured from cfg_width at start
        logic        loopback;        // captured from cfg_loopback at start

        function new(string name = "spi_seq_item");
            super.new(name);
        endfunction

        function string convert2string();
            return $sformatf(
                "%s | MOSI=0x%08h MISO=0x%08h bits=%0d SS_n=%04b mode=%02b lsb=%0b width=%02b lb=%0b",
                super.convert2string(),
                mosi_word, miso_word, bit_count, SS_n,
                observed_mode, lsb_first, width, loopback);
        endfunction

        function string convert2string_stimulus();
            return $sformatf("%s | STIM: MISO=%0b first_bit=%0b",
                super.convert2string(), MISO, first_bit);
        endfunction
    endclass
endpackage