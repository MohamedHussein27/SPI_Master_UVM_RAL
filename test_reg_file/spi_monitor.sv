// =============================================================================
// spi_monitor_pkg.sv  —  Passive SPI monitor
//
// Watches SCLK/MOSI/MISO/SS_n on spi_if.
// Waits for any SS_n bit to go low (transfer start), then samples MOSI and
// MISO on the correct edge based on CPOL/CPHA inferred from cfg_mode:
//
//   Mode 0 (CPOL=0,CPHA=0): sample on rising  SCLK
//   Mode 1 (CPOL=0,CPHA=1): sample on falling SCLK
//   Mode 2 (CPOL=1,CPHA=0): sample on falling SCLK
//   Mode 3 (CPOL=1,CPHA=1): sample on rising  SCLK
//
// After SS_n deasserts, publishes one spi_seq_item per completed transfer.
// The item carries the assembled mosi_word and miso_word (MSB-first in the
// shift register regardless of lsb_first — the scoreboard reverses if needed).
// =============================================================================
package spi_monitor_pkg;
    import spi_seq_item_pkg::*;
    import uvm_pkg::*;
    `include "uvm_macros.svh"

    class spi_monitor extends uvm_monitor;
        `uvm_component_utils(spi_monitor)

        virtual spi_if spi_vif;
        uvm_analysis_port #(spi_seq_item) mon_ap;

        function new(string name = "spi_monitor", uvm_component parent = null);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            mon_ap = new("mon_ap", this);
        endfunction

        task run_phase(uvm_phase phase);
            super.run_phase(phase);
            @(posedge spi_vif.cb_pclk);
            forever begin
                spi_seq_item tr;
                tr = spi_seq_item::type_id::create("tr");
                // ── Wait for a transfer to start: any SS_n bit goes low ────
                // SS_n is on apb_if (SS_n stays there per your tb_top).
                // We observe via spi_if where we assigned ss_n_drive.
                @(posedge spi_vif.cb_pclk);
                if (&spi_vif.ss_n_drive === 1) begin
                    // All SS_n high — no transfer, keep waiting
                    continue;
                end

                // ── Transfer in progress ───────────────────────────────────
                
                tr.mosi_word  = 32'h0;
                tr.miso_word  = 32'h0;
                tr.bit_count  = 0;
                tr.SS_n       = spi_vif.ss_n_drive;
                tr.lsb_first  = spi_vif.cfg_lsb_first;
                tr.width      = spi_vif.cfg_width;
                tr.loopback   = spi_vif.cfg_loopback;
                // Infer CPOL from cfg_mode[1]
                tr.observed_mode = spi_vif.cfg_mode;

                // ── Sample bits on the correct SCLK edge ──────────────────
                // Sample edge is posedge when CPOL==CPHA (modes 0 and 3),
                // negedge when CPOL!=CPHA (modes 1 and 2). FIXED: this used
                // to test cfg_mode[1] (CPOL) alone and ignored CPHA, which
                // happened to be right for modes 0/2 but silently sampled
                // modes 1/3 on the wrong edge.
                while (!(&spi_vif.ss_n_drive)) begin
                    if (spi_vif.cfg_mode[1] == spi_vif.cfg_mode[0])
                        @(posedge spi_vif.SCLK or posedge spi_vif.ss_n_drive[0]);
                    else
                        @(negedge spi_vif.SCLK or posedge spi_vif.ss_n_drive[0]);

                    // If SS_n deasserted before we got an edge, stop
                    if (&spi_vif.ss_n_drive) break;

                    // Shift in MSB-first into the assembled word
                    tr.mosi_word = {tr.mosi_word[30:0], spi_vif.MOSI};
                    // if loopback, fill the miso word from mosi
                    if (spi_vif.cfg_loopback)
                        tr.miso_word = {tr.miso_word[30:0], spi_vif.MOSI};
                    else
                        tr.miso_word = {tr.miso_word[30:0], spi_vif.MISO};
                    tr.bit_count++;
                    `uvm_info("====bit_count====", $sformatf("bit count in spi monitor %0d", tr.bit_count), UVM_MEDIUM)
                    //`uvm_info("=========spi_monitor============", tr.convert2string(), UVM_LOW)
                    //mon_ap.write(tr);
                end

                `uvm_info("=========spi_monitor============", tr.convert2string(), UVM_LOW)
                mon_ap.write(tr);
            end
        endtask
    endclass
endpackage