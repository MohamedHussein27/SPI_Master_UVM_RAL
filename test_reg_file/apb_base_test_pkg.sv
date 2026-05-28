package apb_base_test_pkg;
    import apb_config_obj_pkg::*;
    import apb_env_pkg::*;
    import spi_seq_pkg::*;
    import apb_seq_item_pkg::*;
    import uvm_pkg::*;
    `include "uvm_macros.svh"

    class apb_base_test extends uvm_test;
        `uvm_component_utils(apb_base_test)

        apb_env        env;
        apb_config_obj apb_cfg;

        apb_reset_sequence reset_seq;

        function new(string name="apb_base_test", uvm_component parent=null);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);

            // Factory override (structural requirement)
            apb_seq_item::type_id::set_type_override(apb_seq_item::get_type());

            env     = apb_env::type_id::create("env", this);
            apb_cfg = apb_config_obj::type_id::create("apb_cfg");

            // Get APB interface from config DB
            if (!uvm_config_db #(virtual apb_if)::get(this, "", "apb_V", apb_cfg.apb_vif))
                `uvm_fatal("build_phase", "apb_V not found in config DB")

            // NEW: Get SPI interface from config DB (passive agent)
            if (!uvm_config_db #(virtual spi_if)::get(this, "", "spi_V", apb_cfg.spi_vif))
                `uvm_fatal("build_phase", "spi_V not found in config DB")

            // Set agent activity (APB active, SPI passive)
            apb_cfg.apb_agent = UVM_ACTIVE;
            apb_cfg.spi_agent = UVM_PASSIVE;

            // Pass the configuration object to the environment
            uvm_config_db #(apb_config_obj)::set(this, "*", "CFG", apb_cfg);

            // Create the reset sequence (used in reset_phase)
            reset_seq = apb_reset_sequence::type_id::create("reset_seq", this);
        endfunction

        task reset_phase(uvm_phase phase);
            super.reset_phase(phase);
            phase.raise_objection(this);
            reset_seq.start(env.apb_agt.sqr);
            phase.drop_objection(this);
        endtask

        function void report_phase(uvm_phase phase);
            super.report_phase(phase);
            if (uvm_report_server::get_server().get_severity_count(UVM_ERROR) == 0 &&
                uvm_report_server::get_server().get_severity_count(UVM_FATAL) == 0)
                $display("[TEST_PASSED] %s", get_type_name());
            else
                $display("[TEST_FAILED] %s errors=%0d", get_type_name(),
                    uvm_report_server::get_server().get_severity_count(UVM_ERROR) +
                    uvm_report_server::get_server().get_severity_count(UVM_FATAL));
        endfunction
    endclass
endpackage