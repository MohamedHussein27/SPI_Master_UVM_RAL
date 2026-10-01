package apb_env_pkg;
    // --- APB Imports ---
    import apb_config_obj_pkg::*;
    import apb_seq_item_pkg::*;
    import apb_sequencer_pkg::*;
    import apb_agent_pkg::*;
    import apb_coverage_collector_pkg::*;
    import apb_scoreboard_pkg::*;
    
    // --- SPI Imports ---
    import spi_agent_pkg::*;
    import spi_scoreboard_pkg::*;         
    import spi_coverage_collector_pkg::*; 
    import spi_virtual_sequencer_pkg::*;

    // --- RAL Imports ---
    import spi_reg_block_pkg::*;
    import spi_adapter_pkg::*;
    
    import uvm_pkg::*;
    `include "uvm_macros.svh"

    class apb_env extends uvm_env;
        `uvm_component_utils(apb_env)

        // =====================================================================
        // Components
        // =====================================================================
        // APB Side
        apb_agent              apb_agt;
        apb_scoreboard         apb_sb;
        apb_coverage_collector cov;

        // SPI Side
        spi_agent              spi_agt;
        spi_scoreboard         spi_sb;
        spi_coverage_collector spi_cov;

        // Virtual sequencer — hub for apb_agt.sqr / spi_agt.sqr
        spi_virtual_sequencer  v_sqr;

        // RAL
        spi_reg_block                     reg_model;
        spi_adapter                       adapter;
        uvm_reg_predictor #(apb_seq_item) predictor;

        // Configurations
        apb_config_obj apb_cfg;

        // =====================================================================
        // Methods
        // =====================================================================
        function new(string name="apb_env", uvm_component parent=null);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            
            // 1. Get APB Configuration
            if (!uvm_config_db #(apb_config_obj)::get(this, "", "CFG", apb_cfg))
                `uvm_fatal("build_phase", "apb_env: APB CFG not found")

            // 2. Build APB Components
            apb_agt = apb_agent             ::type_id::create("apb_agt", this);
            apb_sb  = apb_scoreboard        ::type_id::create("apb_sb",  this);
            cov     = apb_coverage_collector::type_id::create("cov",     this);

            // 3. Build SPI Components
            spi_agt = spi_agent             ::type_id::create("spi_agt", this);
            spi_sb  = spi_scoreboard        ::type_id::create("spi_sb",  this);
            spi_cov = spi_coverage_collector::type_id::create("spi_cov", this);

            // 3a. Build the virtual sequencer hub. Built unconditionally —
            // only the tests that actually run a virtual sequence use it,
            // but it's cheap and harmless for every other test to ignore.
            v_sqr   = spi_virtual_sequencer::type_id::create("v_sqr", this);

            // 4. Build RAL Components
            reg_model = spi_reg_block::type_id::create("reg_model");
            reg_model.build();
            reg_model.reset_model();

            adapter   = spi_adapter::type_id::create("adapter");
            predictor = uvm_reg_predictor #(apb_seq_item)::type_id::create("predictor", this);

            // 5. Assign Models and update Config DB
            apb_cfg.reg_model = reg_model;
            
            uvm_config_db #(apb_config_obj)::set(this, "*", "CFG", apb_cfg);
            uvm_config_db #(spi_reg_block) ::set(this, "*", "REG_MODEL", reg_model);
        endfunction

        function void connect_phase(uvm_phase phase);
            super.connect_phase(phase);
            
            // --- RAL Connections ---
            reg_model.apb_map.set_sequencer(apb_agt.sqr, adapter);
            predictor.map     = reg_model.apb_map;
            predictor.adapter = adapter;
            apb_agt.agt_ap.connect(predictor.bus_in);
            
            // --- APB Connections ---
            apb_sb.reg_model = reg_model;
            apb_agt.agt_ap.connect(apb_sb.sb_export); 
            
            cov.reg_model = reg_model;
            apb_agt.agt_ap.connect(cov.cov_export);   

            // --- SPI Connections ---
            spi_sb.reg_model = reg_model; 
            // 1. Connect the SPI Agent's monitor to the Scoreboard's SPI ear
            spi_agt.agt_ap.connect(spi_sb.spi_export); 
            
            // 2. Connect the APB Agent's monitor to the Scoreboard's APB ear
            apb_agt.agt_ap.connect(spi_sb.apb_export);
            
            spi_agt.agt_ap.connect(spi_cov.cov_export);

            // --- Virtual sequencer wiring ---
            // apb_agt.sqr always exists (apb_cfg.apb_agent is always
            // UVM_ACTIVE — every test needs APB). spi_agt.sqr only exists
            // when this test set apb_cfg.spi_agent = UVM_ACTIVE before
            // build_phase ran; otherwise it's still its default (null), so
            // we check for that instead of a separate boolean flag.
            v_sqr.apb_sqr = apb_agt.sqr;
            if (spi_agt.sqr != null)
                v_sqr.spi_sqr = spi_agt.sqr;
        endfunction
    endclass
endpackage