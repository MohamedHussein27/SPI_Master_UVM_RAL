package apb_env_pkg;
    import apb_config_obj_pkg::*;
    import apb_seq_item_pkg::*;
    import apb_sequencer_pkg::*;
    import apb_agent_pkg::*;
    import apb_coverage_collector_pkg::*;
    import apb_scoreboard_pkg::*;
    import uvm_pkg::*;
    `include "uvm_macros.svh"
    class apb_env extends uvm_env;
        `uvm_component_utils (apb_env)

        // agent, scoreboard and coverage collector
        apb_agent agt;
        apb_scoreboard sb;
        apb_coverage_collector cov;

        // configuration object 
        apb_config_obj apb_cfg; // configuration object     
    
        // construction
        function new (string name = "apb_env", uvm_component parent = null);
            super.new(name, parent);
        endfunction


        // new modification: i am using this build phase to get the configuration object for the internal interface
        function void build_phase (uvm_phase phase);
            super.build_phase(phase);
            agt = apb_agent::type_id::create("agt",this);            
            sb = apb_scoreboard::type_id::create("sb", this);
            cov = apb_coverage_collector::type_id::create("cov", this);

            // here we get the cofiguration object
            if(!uvm_config_db #(apb_config_obj)::get(this,"","CFG", apb_cfg)) begin
                    `uvm_fatal("build_phase","agent error");
            end
        endfunction

        // connection between agent and scoreboard and between agent and coverage collector
        function void connect_phase (uvm_phase phase);
            agt.agt_ap.connect(sb.sb_export);
            agt.agt_ap.connect(cov.cov_export);

            // new modification to connect the virtual interface to the coverage virtual interface to cover the internal signals
            cov.apb_internal_vif = apb_cfg.apb_internal_vif;
        endfunction
    endclass
endpackage