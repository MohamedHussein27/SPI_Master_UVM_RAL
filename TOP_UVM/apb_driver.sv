package apb_driver_pkg;
    import apb_shared_pkg::*;
    import apb_config_obj_pkg::*;
    import apb_seq_item_pkg::*;
    import uvm_pkg::*;
    `include "uvm_macros.svh"    
    class apb_driver extends uvm_driver #(apb_seq_item);
        `uvm_component_utils(apb_driver)

        virtual apb_if apb_vif; // virtual interface
        apb_seq_item stim_seq_item; // sequence item

        function new(string name = "apb_driver", uvm_component parent = null);
            super.new(name, parent);
        endfunction

        task run_phase(uvm_phase phase);
            super.run_phase(phase);
            forever begin
                stim_seq_item = apb_seq_item::type_id::create("stim_seq_item");

                seq_item_port.get_next_item(stim_seq_item);
                @(negedge apb_vif.clk);

                apb_vif.PRESETn = stim_seq_item.PRESETn;
                apb_vif.PSEL    = stim_seq_item.PSEL;
                apb_vif.PENABLE = stim_seq_item.PENABLE;
                apb_vif.PWRITE  = stim_seq_item.PWRITE;
                apb_vif.PADDR   = stim_seq_item.PADDR;
                apb_vif.PWDATA  = stim_seq_item.PWDATA;

                //apb_vif.MISO = stim_seq_item.MISO;
                seq_item_port.item_done();
                `uvm_info("run_phase", stim_seq_item.convert2string_stimulus(), UVM_HIGH)
            end
        endtask
    endclass
endpackage