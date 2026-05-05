interface master_if (clk);
    input clk;

    // inputs to DUT
    logic PRESETn;
    logic PENABLE;
    logic PWRITE;
    logic [7:0] PADDR;
    logic [31:0] PWDATA;
    logic MISO;

    // outputs from DUT
    logic [31:0] PRDATA;
    logic PREADY;
    logic PSLVERR;
    logic SCLK;
    logic [3:0] SS_n;
    logic IRQ;

    // Monitor clocking block
    clocking mon_cb @(posedge clk);
        default input #1step;

        // sample everything
        input PRESETn;
        input PENABLE;
        input PWRITE;
        input PADDR;
        input PWDATA;
        input MISO;

        input PRDATA;
        input PREADY;
        input PSLVERR;
        input SCLK;
        input SS_n;
        input IRQ;
    endclocking

endinterface