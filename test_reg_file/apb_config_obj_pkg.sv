package apb_config_obj_pkg;
    import uvm_pkg::*;
    import spi_reg_block_pkg::*;
    `include "uvm_macros.svh"

    class apb_config_obj extends uvm_object;
        `uvm_object_utils(apb_config_obj)

        virtual apb_if  apb_vif;          // APB bus interface (from testbench)
        virtual spi_if  spi_vif;          // NEW: SPI interface (passive monitor)

        // Agent activity settings
        uvm_active_passive_enum apb_agent = UVM_ACTIVE;   // APB agent drives/checks
        uvm_active_passive_enum spi_agent = UVM_PASSIVE;  // SPI agent only monitors

        spi_reg_block reg_model;           // Optional RAL model

        function new(string name="apb_config_obj");
            super.new(name);
        endfunction
    endclass
endpackage