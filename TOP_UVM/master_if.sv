interface master_if (clk);
    input clk;

    // signals
    // inputs
    logic PRESETn;
    logic PENABLE;
    logic PWRITE;
    logic [7:0] PADDR;
    logic [31:0] PWDATA;
    logic MISO;
    // outputs
    logic [31:0] PRDATA;
    logic PREADY;
    logic PSLVERR;
    logic SCLK;
    logic MISO;
    logic [3:0] SS_n;
    logic IRQ;

endinterface
