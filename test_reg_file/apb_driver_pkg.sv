package apb_driver_pkg;
    import apb_config_obj_pkg::*;
    import apb_seq_item_pkg::*;
    import uvm_pkg::*;
    `include "uvm_macros.svh"

    class apb_driver extends uvm_driver #(apb_seq_item);
        `uvm_component_utils(apb_driver)

        virtual apb_if apb_vif;
        apb_seq_item stim_seq_item;

        function new(string name="apb_driver", uvm_component parent=null);
            super.new(name, parent);
        endfunction

        task run_phase(uvm_phase phase);
            super.run_phase(phase);
            apb_vif.PRESETn = 1'b1;
            apb_vif.PSEL    = 1'b0;
            apb_vif.PENABLE = 1'b0;
            apb_vif.PWRITE  = 1'b0;
            apb_vif.PADDR   = 8'h0;
            apb_vif.PWDATA  = 32'h0;

            forever begin
                seq_item_port.get_next_item(stim_seq_item);

                if (!stim_seq_item.PRESETn) begin
                    @(negedge apb_vif.clk);
                    apb_vif.PRESETn = 1'b0;
                    apb_vif.PSEL    = 1'b0;
                    apb_vif.PENABLE = 1'b0;
                    `uvm_info("apb_driver", stim_seq_item.convert2string_stimulus(), UVM_MEDIUM)
                    seq_item_port.item_done();
                    continue;
                end

                // SETUP phase
                @(negedge apb_vif.clk);
                apb_vif.PRESETn = 1'b1;
                apb_vif.PSEL    = 1'b1;
                apb_vif.PENABLE = 1'b0;
                apb_vif.PADDR   = stim_seq_item.PADDR;
                apb_vif.PWRITE  = stim_seq_item.PWRITE;
                apb_vif.PWDATA  = stim_seq_item.PWDATA;

                // ACCESS phase
                @(negedge apb_vif.clk);
                apb_vif.PENABLE = 1'b1;

                // Sample response on posedge AFTER access
                @(posedge apb_vif.clk);
                stim_seq_item.PRDATA  = apb_vif.PRDATA;
                stim_seq_item.PREADY  = apb_vif.PREADY;
                stim_seq_item.PSLVERR = apb_vif.PSLVERR;
                /*
                // IDLE
                @(negedge apb_vif.clk);
                apb_vif.PSEL    = 1'b0;
                apb_vif.PENABLE = 1'b0;*/

                `uvm_info("apb_driver", stim_seq_item.convert2string_stimulus(), UVM_MEDIUM)
                seq_item_port.item_done();
            end
        endtask
    endclass
endpackage
