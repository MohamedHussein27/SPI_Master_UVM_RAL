package apb_env_pkg;
    import apb_config_obj_pkg::*;
    import apb_seq_item_pkg::*;
    import apb_sequencer_pkg::*;
    import apb_agent_pkg::*;
    import apb_coverage_collector_pkg::*;
    import apb_scoreboard_pkg::*;
    
    // NEW: Import the RAL block and adapter packages
    import spi_reg_block_pkg::*;
    import spi_adapter_pkg::*;
    
    import uvm_pkg::*;
    `include "uvm_macros.svh"
    
    class apb_env extends uvm_env;
        `uvm_component_utils (apb_env)

        // agent, scoreboard and coverage collector
        apb_agent agt;
        apb_scoreboard sb;
        apb_coverage_collector cov;

        // configuration object 
        apb_config_obj apb_cfg; 
        
        // =================================================================
        // NEW: RAL Components
        // =================================================================
        spi_reg_block                    reg_model;
        spi_adapter                      adapter;
        uvm_reg_predictor#(apb_seq_item) predictor;
    
        // construction
        function new (string name = "apb_env", uvm_component parent = null);
            super.new(name, parent);
        endfunction

        function void build_phase (uvm_phase phase);
            super.build_phase(phase);
            
            agt = apb_agent::type_id::create("agt",this);            
            sb = apb_scoreboard::type_id::create("sb", this);
            cov = apb_coverage_collector::type_id::create("cov", this);

            adapter   = spi_adapter::type_id::create("adapter");
            predictor = uvm_reg_predictor#(apb_seq_item)::type_id::create("predictor", this);

            // =================================================================
            // NEW: Build the Register Model directly in the Env
            // =================================================================
            reg_model = spi_reg_block::type_id::create("reg_model");
            reg_model.build(); // CRITICAL: This instantiates all 9 internal registers and the map

            // Get the configuration object
            if(!uvm_config_db #(apb_config_obj)::get(this,"","CFG", apb_cfg)) begin
                `uvm_fatal("build_phase","config object error");
            end
        endfunction

        function void connect_phase(uvm_phase phase);
            // 1. Connect agent to scoreboard and coverage collector
            agt.agt_ap.connect(sb.sb_export);
            agt.agt_ap.connect(cov.cov_export);
            cov.apb_internal_vif = apb_cfg.apb_internal_vif;
                    
            if (reg_model != null) begin
                // =================================================================
                // ACTIVE CONNECTION: Enable Frontdoor read()/write()
                // Tell the map which sequencer to use to drive physical bus traffic
                // =================================================================
                reg_model.apb_map.set_sequencer(agt.sqr, adapter);

                // =================================================================
                // PASSIVE CONNECTION: Enable the Predictor
                // Connect the predictor to the map, adapter, and monitor broadcast
                // =================================================================
                predictor.map     = reg_model.apb_map; 
                predictor.adapter = adapter;
                agt.agt_ap.connect(predictor.bus_in);
            end
        endfunction
    endclass
endpackage