package apb_coverage_collector_pkg;
    import apb_seq_item_pkg::*;
    import spi_reg_block_pkg::*; // Import your RAL block package
    import uvm_pkg::*;
    `include "uvm_macros.svh"

    class apb_coverage_collector extends uvm_component;
        `uvm_component_utils(apb_coverage_collector)

        uvm_analysis_export   #(apb_seq_item) cov_export;
        uvm_tlm_analysis_fifo #(apb_seq_item) cov_fifo;

        apb_seq_item            apb_item_cov;

        // =================================================================
        // NEW: Handle to the RAL model
        // =================================================================
        spi_reg_block reg_model;

        // Local variables to hold RAL states for sampling
        logic [1:0]  cg_mode;
        logic [1:0]  cg_width;
        logic        cg_lsb_first;
        logic        cg_loopback;
        logic [15:0] cg_clk_div;
        logic [7:0]  cg_delay;
        
        // Variables for FIFO status coverage
        logic cg_tx_full, cg_tx_empty;
        logic cg_rx_full, cg_rx_empty;

        covergroup apb_Group;
            // 1. APB Transaction Level (Proving every register is accessed)
            cp_paddr: coverpoint apb_item_cov.PADDR {
                bins CTRL={8'h00};     bins STATUS={8'h04}; 
                bins TX_DATA={8'h08};  bins RX_DATA={8'h0C}; 
                bins CLK_DIV={8'h10};  bins SS_CTRL={8'h14};
                bins INT_EN={8'h18};   bins INT_STAT={8'h1C}; 
                bins DELAY={8'h20};
            }
            cp_pwrite: coverpoint apb_item_cov.PWRITE { bins WR={1}; bins RD={0}; }
            cx_reg_rw: cross cp_paddr, cp_pwrite;

            // 2. Configuration State (Sampled from RAL)
            cp_mode:  coverpoint cg_mode  { bins m0={0}; bins m1={1}; bins m2={2}; bins m3={3}; }
            cp_width: coverpoint cg_width { bins w8={0}; bins w16={1}; bins w32={2}; }
            cp_lsb:   coverpoint cg_lsb_first  { bins msb={0}; bins lsb={1}; }
            cp_lb:    coverpoint cg_loopback   { bins off={0}; bins on={1};  }

            cx_mode_width_lsb: cross cp_mode, cp_width, cp_lsb;
            cx_lb_width:       cross cp_lb, cp_width;

            // FIXED: Non-overlapping bins for CLK_DIV
            cp_clk_div: coverpoint cg_clk_div {
                bins d0={0}; bins d1={1}; bins d2={2}; bins d3={3};
                bins d255={255}; bins d1024={1024}; bins d65535={65535};
                bins d_mid={[4:254], [256:1023], [1025:65534]}; 
            }
            
            cp_delay: coverpoint cg_delay {
                bins dly0={0}; bins dly1={1};
                bins dly_lo={[2:127]}; bins dly_hi={[128:255]};
            }

            // NEW: FIFO Status Coverage
            cp_tx_full:  coverpoint cg_tx_full;
            cp_tx_empty: coverpoint cg_tx_empty;
            cp_rx_full:  coverpoint cg_rx_full;
            cp_rx_empty: coverpoint cg_rx_empty;

            // 3. Pin Level
            cp_irq:   coverpoint apb_item_cov.IRQ { bins hi={1}; bins lo={0}; }
            cp_ss_n:  coverpoint apb_item_cov.SS_n {
                bins all_hi={4'hF}; bins ss0={4'hE}; bins ss1={4'hD};
                bins ss2={4'hB}; bins ss3={4'h7};
            }
            cp_rstn:  coverpoint apb_item_cov.PRESETn { bins asserted={0}; bins deasserted={1}; }
        endgroup

        function new(string name="apb_coverage_collector", uvm_component parent=null);
            super.new(name, parent);
            apb_Group = new();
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
            
            if (reg_model == null) begin
                `uvm_fatal("COV", "reg_model is null! Connect it in the Environment.")
            end

            forever begin
                uvm_status_e   reg_status;
                uvm_reg_data_t status_val;

                // Wait for a transaction to complete on the bus
                cov_fifo.get(apb_item_cov);

                // 1. Ask the RAL for mirrored state for NON-VOLATILE registers
                cg_mode      = reg_model.CTRL.MODE.get_mirrored_value();
                cg_width     = reg_model.CTRL.WIDTH.get_mirrored_value();
                cg_lsb_first = reg_model.CTRL.LSB_FIRST.get_mirrored_value();
                cg_loopback  = reg_model.CTRL.LOOPBACK.get_mirrored_value();
                cg_clk_div   = reg_model.CLK_DIV.DIV.get_mirrored_value();
                cg_delay     = reg_model.DELAY.get_mirrored_value();

                // 2. Use zero-time stealth PEEK to get the live VOLATILE physical state
                reg_model.STATUS.peek(reg_status, status_val);
                
                cg_tx_full   = status_val[1];
                cg_tx_empty  = status_val[2];
                cg_rx_full   = status_val[3];
                cg_rx_empty  = status_val[4];

                // 3. Sample the covergroup using those clean variables
                apb_Group.sample();
            end
        endtask
    endclass
endpackage