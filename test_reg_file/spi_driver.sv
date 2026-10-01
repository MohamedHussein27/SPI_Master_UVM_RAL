package spi_driver_pkg;
    import apb_config_obj_pkg::*;
    import spi_seq_item_pkg::*;
    import uvm_pkg::*;
    `include "uvm_macros.svh"

    // =========================================================================
    // spi_driver — drives MISO only (slave side)
    //
    // Launch-edge rule (mirrors the sample-edge rule in spi_monitor):
    //   sample happens on posedge SCLK when CPOL==CPHA (modes 0 and 3),
    //   and on negedge SCLK when CPOL!=CPHA (modes 1 and 2).
    //   Launch is always the OPPOSITE edge from sample.
    //
    // Special case: under CPHA=0 (modes 0 and 2), the first bit of a
    // transfer is valid the moment SS_n asserts — SCLK is still at its idle
    // level and hasn't produced a launch edge yet, so that first bit must be
    // driven immediately rather than on a clock edge. The driving sequence
    // marks this via item.first_bit; the driver itself has no way to know
    // "this is a new transfer" from the pin state alone.
    // =========================================================================
    class spi_driver extends uvm_driver #(spi_seq_item);
        `uvm_component_utils(spi_driver)

        virtual spi_if spi_vif;
        spi_seq_item stim_seq_item;

        function new(string name = "spi_driver", uvm_component parent = null);
            super.new(name, parent);
        endfunction

        function bit launch_is_posedge();
            bit cpol = spi_vif.cfg_mode[1];
            bit cpha = spi_vif.cfg_mode[0];
            bit sample_is_posedge = (cpol == cpha);
            return !sample_is_posedge;
        endfunction

        task run_phase(uvm_phase phase);
            super.run_phase(phase);
            // WE ARE DRIVING ONLY THE MISO
            spi_vif.MISO = 1'b0;
            @(posedge spi_vif.PCLK);

            forever begin
                stim_seq_item = spi_seq_item::type_id::create("stim_seq_item");
                seq_item_port.get_next_item(stim_seq_item);

                if (stim_seq_item.first_bit && (spi_vif.cfg_mode[0] == 1'b0)) begin
                    // CPHA=0: first bit launched pre-clock, at SS_n assertion.
                    spi_vif.MISO = stim_seq_item.MISO;
                end else if (launch_is_posedge()) begin
                    @(posedge spi_vif.SCLK);
                    spi_vif.MISO = stim_seq_item.MISO;
                end else begin
                    @(negedge spi_vif.SCLK);
                    spi_vif.MISO = stim_seq_item.MISO;
                end

                seq_item_port.item_done();
                `uvm_info("spi_driver", stim_seq_item.convert2string_stimulus(), UVM_HIGH)
            end
        endtask
    endclass
endpackage