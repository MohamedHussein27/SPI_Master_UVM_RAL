interface apb_if (input logic PCLK);
    logic clk;
    assign clk = PCLK;

    logic        PRESETn;
    logic        PSEL;
    logic        PENABLE;
    logic        PWRITE;
    logic [7:0]  PADDR;
    logic [31:0] PWDATA;
    logic [31:0] PRDATA;
    logic        PREADY;
    logic        PSLVERR;
    logic        cfg_en;
    logic        cfg_mstr;
    logic [1:0]  cfg_mode;
    logic        cfg_lsb_first;
    logic        cfg_loopback;
    logic [1:0]  cfg_width;
    logic [15:0] cfg_clk_div;
    logic [7:0]  cfg_delay;
    logic [3:0]  SS_n;
    logic [31:0] tx_word;
    logic        tx_empty;
    logic        tx_pop;
    logic        rx_push_valid;
    logic [31:0] rx_push_data;
    logic        busy_in;
    logic        transfer_done_pulse;
    logic        IRQ;

    clocking mon_cb @(posedge PCLK);
        default input #1step output #1step;
        input PRESETn, PSEL, PENABLE, PWRITE, PADDR, PWDATA;
        input PRDATA, PREADY, PSLVERR;
        input SS_n, IRQ;
    endclocking
endinterface
