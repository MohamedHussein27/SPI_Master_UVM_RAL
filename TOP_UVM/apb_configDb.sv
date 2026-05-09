// =============================================================================
// apb_config_obj_pkg.sv  —  FIXED
// Bug fix: active_or_passive fields must be typed uvm_active_passive_enum,
//          not the enum type name itself (syntax error in original)
// Also: added reg_model handle so sequences can access RAL from config_db
// =============================================================================
package apb_config_obj_pkg;
    import uvm_pkg::*;
    import spi_reg_block_pkg::*;
    `include "uvm_macros.svh"
 
    class apb_config_obj extends uvm_object;
        `uvm_object_utils(apb_config_obj)
 
        // ── Virtual interfaces ────────────────────────────────────────────
        virtual apb_if           apb_vif;          // main APB + SPI pin IF
        virtual apb_internal_if  apb_internal_vif; // internal signals for coverage
 
        // ── Agent active/passive settings ────────────────────────────────
        // FIXED: type is uvm_active_passive_enum, not the bare enum name
        uvm_active_passive_enum spi_master_agent = UVM_ACTIVE;
        uvm_active_passive_enum spi_core_agent   = UVM_PASSIVE;
        uvm_active_passive_enum apb_agent        = UVM_PASSIVE;
 
        // ── RAL model handle ─────────────────────────────────────────────
        // Shared with sequences so they can call reg_model.CTRL.write() etc.
        spi_reg_block reg_model;
 
        function new(string name = "apb_config_obj");
            super.new(name);
        endfunction
    endclass
endpackage