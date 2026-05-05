package apb_monitor_pkg;
    import apb_seq_item_pkg::*;
    import uvm_pkg::*;
    `include "uvm_macros.svh"   
    class apb_monitor extends uvm_monitor;
        `uvm_component_utils(apb_monitor)

        virtual apb_if apb_vif; // virtual interface
        apb_seq_item rsp_seq_item; // sequence item
        uvm_analysis_port #(apb_seq_item) mon_ap;

        function new(string name = "apb_monitor", uvm_component parent = null);
            super.new(name, parent);
        endfunction

        // building share point
        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            mon_ap = new("mon_ap", this);
        endfunction

        task run_phase(uvm_phase phase);
            super.run_phase(phase);
            forever begin
                rsp_seq_item = apb_seq_item::type_id::create("rsp_seq_item");
                @(counter_vif.mon_cb); // monitor at clocking block
                

                // assigning interface data to class transaction object
                rsp_seq_item.PRESETn    = apb_vif.PRESETn;
                rsp_seq_item.PSEL       = apb_vif.PSEL;
                rsp_seq_item.PENABLE    = apb_vif.PENABLE;
                rsp_seq_item.PWRITE     = apb_vif.PWRITE;
                rsp_seq_item.PADDR      = apb_vif.PADDR;
                rsp_seq_item.PWDATA     = apb_vif.PWDATA;
                rsp_seq_item.PRDATA     = apb_vif.PRDATA;
                rsp_seq_item.PREADY     = apb_vif.PREADY;
                rsp_seq_item.PSLVERR    = apb_vif.PSLVERR;

                
                rsp_seq_item.SCLK       = apb_vif.SCLK;
                rsp_seq_item.MOSI       = apb_vif.MOSI;
                rsp_seq_item.MISO       = apb_vif.MISO;

                rsp_seq_item.SS_n       = apb_vif.SS_n;
                rsp_seq_item.IRQ        = apb_vif.IRQ;

                mon_ap.write(rsp_seq_item);
                `uvm_info("run_phase", rsp_seq_item.convert2string(), UVM_HIGH);
            end
        endtask
    endclass
endpackage