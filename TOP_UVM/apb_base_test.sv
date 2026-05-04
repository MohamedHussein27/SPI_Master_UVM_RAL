// base test to biuld the environment and run the reset sequence in the reset phase and get the virtual interfaces from top

package apb_base_test_pkg;
    import apb_config_obj_pkg::*;
    import apb_env_pkg::*;
    import apb_reset_sequence_pkg::*;

    import uvm_pkg::*;
    `include "uvm_macros.svh"

    class apb_base_test extends uvm_test;
        `uvm_component_utils(apb_base_test)

        apb_env env; 
        apb_config_obj apb_cfg;    
        
        // Sequence Handles
        apb_reset_sequence        reset_seq;


        function new(string name = "apb_base_test", uvm_component parent = null);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            // Environment and Config Object Creation
            env    = apb_env::type_id::create("env", this);
            apb_cfg = apb_config_obj::type_id::create("apb_cfg");

            // Sequence Creation
            reset_seq        = apb_reset_sequence::type_id::create("reset_seq");

            // Config DB gets
            if (!uvm_config_db #(virtual apb_if)::get(this,"","apb_V", apb_cfg.apb_vif))
                `uvm_fatal("build_phase", "Main interface not found");

            if (!uvm_config_db #(virtual apb_internal_if)::get(this,"","apb_IV", apb_cfg.apb_internal_vif))
                `uvm_fatal("build_phase", "Internal interface not found");

            // assigning which agent is active or passive in the configuration object
            apb_cfg.spi_master_agent = UVM_ACTIVE;
            apb_cfg.spi_core_agent   = UVM_PASSIVE;
            apb_cfg.apb_agent        = UVM_PASSIVE;

            uvm_config_db #(apb_config_obj)::set(this,"*","CFG", apb_cfg);
        endfunction

        task reset_phase(uvm_phase phase);
            super.reset_phase(phase);
            phase.raise_objection(this);

            //  Initial Reset to start the simulation
            `uvm_info("reset_phase", "Initial reset asserted", UVM_LOW)
            reset_seq.start(env.agt.sqr);
            `uvm_info("reset_phase", "Initial reset deasserted", UVM_LOW)

            phase.drop_objection(this);
        endtask
    endclass
endpackage