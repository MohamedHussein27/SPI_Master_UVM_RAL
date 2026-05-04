package apb_config_obj_pkg;
    import uvm_pkg::*;
    `include "uvm_macros.svh"
    class apb_config_obj extends uvm_object;
        `uvm_object_utils(apb_config_obj)

        // virtual interface (main)
        virtual apb_if apb_vif;

        // virtual interface (internal)
        virtual apb_internal_if apb_internal_vif;

        // active or passive agent
        uvm_active_passive_enum active_or_passive;

        active_or_passive spi_master_agent;
        active_or_passive spi_core_agent;
        active_or_passive apb_agent;

        // constructor
        function new(string name = "apb_config_obj");
            super.new(name);
        endfunction
    endclass
endpackage