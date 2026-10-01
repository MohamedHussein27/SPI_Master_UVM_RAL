package apb_scoreboard_pkg;
    import apb_seq_item_pkg::*;
    import spi_reg_block_pkg::*;
    import uvm_pkg::*;
    `include "uvm_macros.svh"

    class apb_scoreboard extends uvm_scoreboard;
        `uvm_component_utils(apb_scoreboard)

        uvm_analysis_export #(apb_seq_item) sb_export;
        uvm_tlm_analysis_fifo #(apb_seq_item) sb_fifo;

        spi_reg_block reg_model;

        int pass_count = 0;
        int fail_count = 0;

        function new(string name="apb_scoreboard", uvm_component parent=null);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            sb_export = new("sb_export", this);
            sb_fifo   = new("sb_fifo",   this);
        endfunction

        function void connect_phase(uvm_phase phase);
            super.connect_phase(phase);
            sb_export.connect(sb_fifo.analysis_export);
        endfunction

        function void sb_error(string msg);
            `uvm_error("SCOREBOARD", msg)
            $display("[SCOREBOARD_ERROR] %s", msg);
            fail_count++;
        endfunction

        function void check_rw_read(string reg_name, uvm_reg_data_t prdata,
                                     uvm_reg_data_t mirror, uvm_reg_data_t mask);
            if ((prdata & mask) !== (mirror & mask))
                sb_error($sformatf("R1 %s READ: DUT=0x%08h mirror=0x%08h mask=0x%08h",
                    reg_name, prdata&mask, mirror&mask, mask));
            else pass_count++;
        endfunction

        task run_phase(uvm_phase phase);
            apb_seq_item tr;
            super.run_phase(phase);
            forever begin
                sb_fifo.get(tr);
                check_transaction(tr);
            end
        endtask

        function void check_transaction(apb_seq_item tr);
            if (tr.PREADY !== 1'b1)
                sb_error($sformatf("R22 PREADY=%0b PADDR=0x%02h", tr.PREADY, tr.PADDR));
            else pass_count++;

            if (tr.PSLVERR !== 1'b0)
                sb_error($sformatf("R22 PSLVERR=%0b PADDR=0x%02h", tr.PSLVERR, tr.PADDR));
            else pass_count++;

            if (!tr.PWRITE) begin
                case (tr.PADDR)
                    8'h00: check_rw_read("CTRL",    tr.PRDATA, reg_model.CTRL.get_mirrored_value(),    32'hFF);
                    8'h10: check_rw_read("CLK_DIV", tr.PRDATA, reg_model.CLK_DIV.get_mirrored_value(), 32'hFFFF);
                    8'h14: check_rw_read("SS_CTRL", tr.PRDATA, reg_model.SS_CTRL.get_mirrored_value(), 32'hFF);
                    8'h18: check_rw_read("INT_EN",  tr.PRDATA, reg_model.INT_EN.get_mirrored_value(),  32'h1F);
                    8'h20: check_rw_read("DELAY",   tr.PRDATA, reg_model.DELAY.get_mirrored_value(),   32'hFF);
                    8'h08: if (tr.PRDATA !== 32'h0)
                               sb_error($sformatf("TX_DATA WO read=0x%08h (exp 0)", tr.PRDATA));
                           else pass_count++;
                    default: if (tr.PADDR >= 8'h24)
                                 if (tr.PRDATA !== 32'h0)
                                     sb_error($sformatf("R23 reserved 0x%02h = 0x%08h", tr.PADDR, tr.PRDATA));
                                 else pass_count++;
                endcase
            end

            if (tr.PRESETn) begin
                uvm_status_e   status;
                uvm_reg_data_t stat_val;
                logic [4:0]    stat_m;
                logic [4:0]    en_m;
                logic          irq_ex;

                // 1. Use zero-time backdoor peek to get live volatile state
                reg_model.INT_STAT.peek(status, stat_val);
                
                stat_m = stat_val[4:0];
                en_m   = reg_model.INT_EN.get_mirrored_value()[4:0];
                irq_ex = |(stat_m & en_m);
                
                if (tr.IRQ !== irq_ex)
                    sb_error($sformatf("R16 IRQ=%0b exp=%0b INT_STAT=0x%02h INT_EN=0x%02h",
                        tr.IRQ, irq_ex, stat_m, en_m));
                else pass_count++;

                begin
                    logic [3:0] ss_en  = reg_model.SS_CTRL.get_mirrored_value()[3:0];
                    logic [3:0] ss_val = reg_model.SS_CTRL.get_mirrored_value()[7:4];
                    logic [3:0] ss_exp = (~ss_en | ss_val);
                    if (tr.SS_n !== ss_exp)
                        sb_error($sformatf("R20 SS_n=%04b exp=%04b", tr.SS_n, ss_exp));
                    else pass_count++;
                end
            end
        endfunction

        function void report_phase(uvm_phase phase);
            super.report_phase(phase);
            `uvm_info("SCOREBOARD", $sformatf("PASS=%0d FAIL=%0d", pass_count, fail_count), UVM_NONE)
        endfunction
    endclass
endpackage