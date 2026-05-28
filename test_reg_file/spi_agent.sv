// =============================================================================
// spi_agent_pkg.sv
//
// The SPI agent can be ACTIVE or PASSIVE.
//   - ACTIVE: Instantiates monitor, sequencer, and driver (drives MISO).
//   - PASSIVE: Instantiates ONLY the monitor. 
//
// Note: If instantiated as PASSIVE, the top-level TB or interface MUST
// provide a weak pull-down on MISO to prevent floating 'X' propagation 
// during loopback tests.
// =============================================================================
package spi_agent_pkg;
    import apb_config_obj_pkg::*;
    import spi_seq_item_pkg::*;
    import spi_sequencer_pkg::*;
    import spi_driver_pkg::*;
    import spi_monitor_pkg::*;
    import uvm_pkg::*;
    `include "uvm_macros.svh"

    class spi_agent extends uvm_agent;
        `uvm_component_utils(spi_agent)

        apb_config_obj spi_cfg;
        spi_sequencer  sqr;
        spi_driver     drv;
        spi_monitor    mon;

        uvm_analysis_port #(spi_seq_item) agt_ap;

        function new(string name = "spi_agent", uvm_component parent = null);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            if (!uvm_config_db #(apb_config_obj)::get(this, "", "CFG", spi_cfg))
                `uvm_fatal("build_phase", "spi_agent: SPI_CFG not found")

            // Monitor and Analysis Port are ALWAYS created
            mon    = spi_monitor::type_id::create("mon", this);
            agt_ap = new("agt_ap", this);

            // Sequencer and Driver are ONLY created if the agent is ACTIVE
            if (spi_cfg.spi_agent == UVM_ACTIVE) begin
                sqr = spi_sequencer::type_id::create("sqr", this);
                drv = spi_driver::type_id::create("drv", this);
            end
        endfunction

        function void connect_phase(uvm_phase phase);
            super.connect_phase(phase);
            
            // Monitor connections happen regardless of active/passive
            mon.spi_vif = spi_cfg.spi_vif;
            mon.mon_ap.connect(agt_ap);

            // Driver connections ONLY happen if ACTIVE
            if (spi_cfg.spi_agent == UVM_ACTIVE) begin
                drv.spi_vif = spi_cfg.spi_vif;
                drv.seq_item_port.connect(sqr.seq_item_export);
            end
        endfunction
    endclass
endpackage