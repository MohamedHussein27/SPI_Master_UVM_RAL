`timescale 1ns/1ps
import uvm_pkg::*;
`include "uvm_macros.svh"
import apb_test_pkg::*;

module tb_top;

    bit PCLK;
    initial PCLK = 0;
    always #5 PCLK = ~PCLK;

    // -------------------------------------------------------------------------
    // Interfaces
    // -------------------------------------------------------------------------
    apb_if          apbif    (.PCLK(PCLK));
    spi_if          spiif    (.PCLK(PCLK)); // NEW: Virtual interface for the SPI Agent

    // -------------------------------------------------------------------------
    // DUT Instantiation (Top-Level Wrapper)
    // -------------------------------------------------------------------------
    spi_master u_dut (
        .PCLK        (PCLK),
        .PRESETn     (apbif.PRESETn),
        
        // APB Pins
        .PSEL        (apbif.PSEL),
        .PENABLE     (apbif.PENABLE),
        .PWRITE      (apbif.PWRITE),
        .PADDR       (apbif.PADDR), 
        .PWDATA      (apbif.PWDATA),
        .PRDATA      (apbif.PRDATA),
        .PREADY      (apbif.PREADY),
        .PSLVERR     (apbif.PSLVERR),
        .IRQ         (apbif.IRQ),

        // SPI Pins (Connected to the new spi_if)
        .SCLK        (spiif.SCLK),
        .MOSI        (spiif.MOSI),
        .MISO        (spiif.MISO),
        .SS_n        (apbif.SS_n)
    );


    // APB RegFile interface internals to be monitored correctly
    assign apbif.cfg_en              = u_dut.cfg_en;
    assign apbif.cfg_mstr            = u_dut.cfg_mstr;
    assign apbif.cfg_mode            = u_dut.cfg_mode;
    assign apbif.cfg_lsb_first       = u_dut.cfg_lsb_first;
    assign apbif.cfg_loopback        = u_dut.cfg_loopback;
    assign apbif.cfg_width           = u_dut.cfg_width;
    assign apbif.cfg_clk_div         = u_dut.cfg_clk_div;
    assign apbif.cfg_delay           = u_dut.cfg_delay;
    assign apbif.tx_word             = u_dut.tx_word;
    assign apbif.tx_empty            = u_dut.tx_empty;
    
    assign apbif.tx_pop              = u_dut.tx_pop;
    assign apbif.rx_push_valid       = u_dut.rx_push_valid;
    assign apbif.rx_push_data        = u_dut.rx_push_data;
    assign apbif.busy_in             = u_dut.busy;
    assign apbif.transfer_done_pulse = u_dut.transfer_done_pulse;


    // SPI core interface internals to be monitored correctly
    assign spiif.PRESETn             = u_dut.PRESETn;

    assign spiif.cfg_en              = u_dut.cfg_en;
    assign spiif.cfg_mstr            = u_dut.cfg_mstr;
    assign spiif.cfg_mode            = u_dut.cfg_mode;
    assign spiif.cfg_lsb_first       = u_dut.cfg_lsb_first;
    assign spiif.cfg_loopback        = u_dut.cfg_loopback;
    assign spiif.cfg_width           = u_dut.cfg_width;
    assign spiif.cfg_clk_div         = u_dut.cfg_clk_div;
    assign spiif.cfg_delay           = u_dut.cfg_delay;
    assign spiif.tx_word             = u_dut.tx_word;
    assign spiif.tx_empty            = u_dut.tx_empty;

    assign spiif.ss_n_drive          = u_dut.ss_n_int;

    assign spiif.tx_pop              = u_dut.tx_pop;
    assign spiif.rx_push_valid       = u_dut.rx_push_valid;
    assign spiif.rx_push_data        = u_dut.rx_push_data;
    assign spiif.busy                = u_dut.busy; // FIX: Added missing semicolon
    assign spiif.transfer_done_pulse = u_dut.transfer_done_pulse;

    // -------------------------------------------------------------------------
    // Config DB Setup
    // -------------------------------------------------------------------------
    initial begin
        // FIX: Changed scope string to "*" for safer UVM tree parsing
        uvm_config_db #(virtual apb_if)::set(null, "*", "apb_V", apbif);
        uvm_config_db #(virtual spi_if)::set(null, "*", "spi_V", spiif);
        
        run_test("sanity_test");
    end

endmodule
