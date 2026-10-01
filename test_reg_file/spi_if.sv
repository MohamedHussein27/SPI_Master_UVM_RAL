`timescale 1ns/1ps

interface spi_if (
    input logic PCLK
);
    // -------------------------------------------------------------------------
    // Global / Physical Pins
    // -------------------------------------------------------------------------
    logic        PRESETn;
    logic        SCLK;
    logic        MOSI;
    logic         MISO;
    // FIXED: the old comment here claimed a weak pull-down, but nothing
    // actually drove MISO when the SPI agent is passive — it just floated
    // at X. Harmless today only because every existing test runs with
    // CTRL.LOOPBACK=1 (which mux'es MISO out inside spi_core entirely), but
    // unsafe the moment a passive, non-loopback test exists. A plain
    // initial-block default is enough: it drives once at time 0 and never
    // conflicts with the driver, which (when active) only starts writing
    // MISO later, from its own run_phase.
    initial MISO = 1'b0;
    logic [3:0]  SS_n;

    // -------------------------------------------------------------------------
    // Core Configuration & Status (Regfile <-> Core)
    // -------------------------------------------------------------------------
    logic        cfg_en;
    logic        cfg_mstr;
    logic [1:0]  cfg_mode;
    logic        cfg_lsb_first;
    logic        cfg_loopback;
    logic [1:0]  cfg_width;
    logic [15:0] cfg_clk_div;
    logic [7:0]  cfg_delay;
    logic [3:0]  ss_n_drive;    
    
    logic [31:0] tx_word;
    logic        tx_empty;
    logic        tx_pop;        
    logic        rx_push_valid; 
    logic [31:0] rx_push_data;
    logic        busy;
    logic        transfer_done_pulse;

    // =========================================================================
    // Clocking Block 1: PCLK Domain (For Passive Monitoring of Core Internals)
    // =========================================================================
    // Uses the system clock. The monitor will use this to safely sample 
    // configurations and FIFO flags exactly as the SPI Core sees them.
    clocking cb_pclk @(posedge PCLK);
        default input #1step output #1step; 
        
        // Everything here is an input because the TB is only monitoring them
        input PRESETn;
        input cfg_en, cfg_mstr, cfg_mode, cfg_lsb_first, cfg_loopback;
        input cfg_width, cfg_clk_div, cfg_delay, ss_n_drive;
        input tx_word, tx_empty, tx_pop;
        input rx_push_valid, rx_push_data;
        input busy, transfer_done_pulse;
    endclocking

    // =========================================================================
    // Clocking Block 2: SCLK Domain (For Active Slave / Physical Pin Monitoring)
    // =========================================================================
    // Uses the SPI clock. The Driver will use this to drive MISO, and the 
    // Monitor will use this to sample MOSI.
    /*clocking cb_sclk @(posedge SCLK);
        default input #1step output #1ns;
        
        // The Slave TB samples MOSI and SS_n, and drives MISO
        input  MOSI;
        input  SS_n;
        output MISO;
    endclocking*/

endinterface