interface apb_if (
    input logic PCLK
);

    // System signals
    logic        PRESETn;

    // APB slave
    logic        PSEL;
    logic        PENABLE;
    logic        PWRITE;
    logic [7:0]  PADDR;
    logic [31:0] PWDATA;
    logic [31:0] PRDATA;
    logic        PREADY;
    logic        PSLVERR;

    // Configuration to core
    logic        cfg_en;
    logic        cfg_mstr;
    logic [1:0]  cfg_mode;
    logic        cfg_lsb_first;
    logic        cfg_loopback;
    logic [1:0]  cfg_width;
    logic [15:0] cfg_clk_div;
    logic [7:0]  cfg_delay;

    // SS lane drive (combinational, outputs via SS_n)
    logic [3:0]  SS_n;

    // TX FIFO interface to core
    logic [31:0] tx_word;        // head of TX FIFO
    logic        tx_empty;
    logic        tx_pop;         // core pops one word

    // RX FIFO interface from core
    logic        rx_push_valid;
    logic [31:0] rx_push_data;

    // Core status -> regfile
    logic        busy_in;
    logic        transfer_done_pulse;

    // Aggregate interrupt
    logic        IRQ;

    // Design module modport
    modport DUT (
        input  PCLK,
        input  PRESETn,
        input  PSEL,
        input  PENABLE,
        input  PWRITE,
        input  PADDR,
        input  PWDATA,
        input  tx_pop,
        input  rx_push_valid,
        input  rx_push_data,
        input  busy_in,
        input  transfer_done_pulse,

        output PRDATA,
        output PREADY,
        output PSLVERR,
        output cfg_en,
        output cfg_mstr,
        output cfg_mode,
        output cfg_lsb_first,
        output cfg_loopback,
        output cfg_width,
        output cfg_clk_div,
        output cfg_delay,
        output SS_n,
        output tx_word,
        output tx_empty,
        output IRQ
    );

    // Optional: Testbench/Master modport
    modport TB (
        output PCLK,
        output PRESETn,
        output PSEL,
        output PENABLE,
        output PWRITE,
        output PADDR,
        output PWDATA,
        output tx_pop,
        output rx_push_valid,
        output rx_push_data,
        output busy_in,
        output transfer_done_pulse,

        input  PRDATA,
        input  PREADY,
        input  PSLVERR,
        input  cfg_en,
        input  cfg_mstr,
        input  cfg_mode,
        input  cfg_lsb_first,
        input  cfg_loopback,
        input  cfg_width,
        input  cfg_clk_div,
        input  cfg_delay,
        input  SS_n,
        input  tx_word,
        input  tx_empty,
        input  IRQ
    );

endinterface