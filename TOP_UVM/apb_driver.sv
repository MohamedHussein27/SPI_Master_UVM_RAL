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
            
            // 1. Initialize default idle state
            apb_vif.PSEL    <= 1'b0;
            apb_vif.PENABLE <= 1'b0;

            forever begin
                // Get the translated item from the sequencer (from RAL adapter)
                seq_item_port.get_next_item(stim_seq_item);

                // ==========================================
                // SETUP PHASE (Cycle 1)
                // ==========================================
                @(negedge apb_vif.clk);
                apb_vif.PRESET  <= 1'b0;         // Ensure PRESET is low for normal operation 
                apb_vif.PSEL    <= 1'b1;         // PSEL goes high first 
                apb_vif.PENABLE <= 1'b0;         // PENABLE must remain 0 during setup 
                apb_vif.PADDR   <= stim_seq_item.PADDR; 
                apb_vif.PWRITE  <= stim_seq_item.PWRITE; 
                
                if (stim_seq_item.PWRITE) begin
                    apb_vif.PWDATA <= stim_seq_item.PWDATA; 
                end

                // ==========================================
                // ACCESS PHASE (Cycle 2)
                // ==========================================
                @(negedge apb_vif.clk); 
                apb_vif.PENABLE <= 1'b1;         // Assert PENABLE in the access phase 


                `uvm_info("run_phase", stim_seq_item.convert2string_stimulus(), UVM_HIGH)
                
                // Unblock the sequencer so the RAL sequence can continue
                seq_item_port.item_done();
            end
        endtask
    endclass
endpackage