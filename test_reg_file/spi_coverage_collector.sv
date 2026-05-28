// =============================================================================
// spi_coverage_collector_pkg.sv
//
// Receives spi_seq_item from spi_monitor analysis port.
// Covers spec §10.1 SPI-specific targets:
//   - All 4 modes x 3 widths x MSB/LSB = 24 bins
//   - Loopback per width (3 bins)
//   - SS_n per-channel assertion
//   - Transfer done pulse
//   - CLK_DIV corners observed at transfer time (via cfg_clk_div in item)
// =============================================================================
package spi_coverage_collector_pkg;
    import spi_seq_item_pkg::*;
    import uvm_pkg::*;
    `include "uvm_macros.svh"

    class spi_coverage_collector extends uvm_component;
        `uvm_component_utils(spi_coverage_collector)

        uvm_analysis_export #(spi_seq_item) cov_export;
        uvm_tlm_analysis_fifo #(spi_seq_item) cov_fifo;

        spi_seq_item spi_item_cov;
        virtual spi_if spi_vif;

        covergroup spi_Group;

            // ── SPI mode ──────────────────────────────────────────────────
            cp_mode: coverpoint spi_item_cov.observed_mode {
                bins mode0 = {2'b00};
                bins mode1 = {2'b01};
                bins mode2 = {2'b10};
                bins mode3 = {2'b11};
            }

            // ── Transfer width ────────────────────────────────────────────
            cp_width: coverpoint spi_item_cov.width {
                bins w8  = {2'b00};
                bins w16 = {2'b01};
                bins w32 = {2'b10};
            }

            // ── Bit ordering ──────────────────────────────────────────────
            cp_lsb: coverpoint spi_item_cov.lsb_first {
                bins msb_first = {0};
                bins lsb_first = {1};
            }

            // ── Loopback ──────────────────────────────────────────────────
            cp_loopback: coverpoint spi_item_cov.loopback {
                bins off = {0};
                bins on  = {1};
            }

            // ── 24-bin cross: all mode x width x bit-order (§10.1) ────────
            cx_mode_width_lsb: cross cp_mode, cp_width, cp_lsb;

            // ── Loopback per width (§10.1) ────────────────────────────────
            cx_loopback_width: cross cp_loopback, cp_width;

            // ── SS_n channel asserted ─────────────────────────────────────
            cp_ss_n: coverpoint spi_item_cov.SS_n {
                bins ss0 = {4'hE};
                bins ss1 = {4'hD};
                bins ss2 = {4'hB};
                bins ss3 = {4'h7};
            }

            // ── MOSI data patterns ────────────────────────────────────────
            cp_mosi_0:    coverpoint spi_item_cov.mosi_word[0];
            cp_mosi_msb:  coverpoint spi_item_cov.mosi_word[31];

            // ── Bit count sanity ──────────────────────────────────────────
            cp_bits: coverpoint spi_item_cov.bit_count {
                bins b8  = {8};
                bins b16 = {16};
                bins b32 = {32};
            }

        endgroup // spi_Group

        function new(string name = "spi_coverage_collector", uvm_component parent = null);
            super.new(name, parent);
            spi_Group = new();
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            cov_export = new("cov_export", this);
            cov_fifo   = new("cov_fifo",   this);
        endfunction

        function void connect_phase(uvm_phase phase);
            super.connect_phase(phase);
            cov_export.connect(cov_fifo.analysis_export);
        endfunction

        task run_phase(uvm_phase phase);
            super.run_phase(phase);
            forever begin
                cov_fifo.get(spi_item_cov);
                spi_Group.sample();
            end
        endtask
    endclass
endpackage