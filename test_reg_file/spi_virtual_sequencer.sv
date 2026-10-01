// =============================================================================
// spi_virtual_sequencer.sv
//
// Physical UVM component acting as a hub for the two real sequencers. It
// generates no items of its own (hence plain uvm_sequencer, no item type) —
// it only holds pointers so virtual sequences can reach both physical
// sequencers through a single .start() target.
// =============================================================================
package spi_virtual_sequencer_pkg;
    import uvm_pkg::*;
    import apb_sequencer_pkg::*;
    import spi_sequencer_pkg::*;
    `include "uvm_macros.svh"

    class spi_virtual_sequencer extends uvm_sequencer;
        `uvm_component_utils(spi_virtual_sequencer)

        // Handles to the physical sequencers, wired up in apb_env's
        // connect_phase. spi_sqr is only non-null when the SPI agent is
        // UVM_ACTIVE for this test — see apb_env_pkg.sv.
        apb_sequencer apb_sqr;
        spi_sequencer spi_sqr;

        function new(string name = "spi_virtual_sequencer", uvm_component parent = null);
            super.new(name, parent);
        endfunction
    endclass
endpackage