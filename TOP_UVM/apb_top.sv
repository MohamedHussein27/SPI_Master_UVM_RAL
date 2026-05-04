import apb_test_pkg::*;
import apb_env_pkg::*;
import uvm_pkg::*;
`include "uvm_macros.svh"

module apb_top();
    bit clk;

    initial begin
        forever #1 clk = ~clk;
    end

    apb_if apbif (clk);
    apb_internal_if apb_int_if(); // to monitor internals in the dut
    spi_master dut (apbif);

    // setting the virtual interface to be accessible by the test
    initial begin
        uvm_config_db #(virtual apb_if)::set(null, "uvm_test_top", "apb_V", apbif); // main interface
        uvm_config_db #(virtual apb_internal_if)::set(null, "uvm_test_top", "apb_IV", apb_int_if);
        run_test ("apb_test");
    end

    // i wanted to monitor internal signlas in my design for coverage purposes so,
    // i made a new virtual interface that only contains them 
    // assign the dut internals to the internal interface 
    assign apb_int_if.cfg_en    = dut.cfg_en;
    assign apb_int_if.cfg_mstr   = dut.cfg_mstr;
    assign apb_int_if.cfg_mode     = dut.cfg_mode;
    assign apb_int_if.cfg_lsb_first = dut.cfg_lsb_first;
    assign apb_int_if.cfg_loopback      = dut.cfg_loopback;
    assign apb_int_if.cfg_width        = dut.cfg_width;
    assign apb_int_if.cfg_clk_div      = dut.cfg_clk_div;
    assign apb_int_if.cfg_delay        = dut.cfg_delay;
    assign apb_int_if.tx_word         = dut.tx_word;
    assign apb_int_if.tx_empty        = dut.tx_empty;
    assign apb_int_if.tx_pop          = dut.tx_pop;
    assign apb_int_if.rx_push_valid   = dut.rx_push_valid;
    assign apb_int_if.rx_push_data    = dut.rx_push_data;
    assign apb_int_if.busy            = dut.busy;
    assign apb_int_if.transfer_done_pulse = dut.transfer_done_pulse;
    assign apb_int_if.ss_n_int         = dut.ss_n_int;

endmodule