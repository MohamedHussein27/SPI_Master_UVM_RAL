
package spi_driver_pkg;
    import apb_config_obj_pkg::*;
    import spi_seq_item_pkg::*;
    import uvm_pkg::*;
    `include "uvm_macros.svh"

    class spi_driver extends uvm_driver #(spi_seq_item);
        `uvm_component_utils(spi_driver)

        virtual spi_if spi_vif;
        spi_seq_item stim_seq_item;

        function new(string name = "spi_driver", uvm_component parent = null);
            super.new(name, parent);
        endfunction

        task run_phase(uvm_phase phase);
            super.run_phase(phase);
            // WE ARE DRIVING ONLY THE MISO
            spi_vif.MISO    = 1'b0;
            @(posedge spi_vif.PCLK);

            forever begin
                stim_seq_item = spi_seq_item::type_id::create("stim_seq_item");
                seq_item_port.get_next_item(stim_seq_item);

                // Drive on negedge but at the SCLK negedge not the PCLK
                @(negedge spi_vif.SCLK);
                spi_vif.MISO    = stim_seq_item.MISO;


                seq_item_port.item_done();
                `uvm_info("spi_driver", stim_seq_item.convert2string_stimulus(), UVM_HIGH)
            end
        endtask
    endclass
endpackage