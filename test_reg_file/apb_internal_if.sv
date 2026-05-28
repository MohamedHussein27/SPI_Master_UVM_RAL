interface apb_internal_if;
    logic        cfg_en;
    logic        cfg_mstr;
    logic [1:0]  cfg_mode;
    logic        cfg_lsb_first;
    logic        cfg_loopback;
    logic [1:0]  cfg_width;
    logic [15:0] cfg_clk_div;
    logic [7:0]  cfg_delay;
    logic [31:0] tx_word;
    logic        tx_empty;
    logic        tx_pop;
    logic        rx_push_valid;
    logic [31:0] rx_push_data;
    logic        busy;
    logic        transfer_done_pulse;
    logic [3:0]  ss_n_int;
endinterface
