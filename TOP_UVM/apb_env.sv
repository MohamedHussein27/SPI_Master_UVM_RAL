// =============================================================================
// apb_env_pkg.sv  —  Complete environment with two agents + two scoreboards
//
// Components:
//   apb_agt       — Active APB agent (drives APB via RAL sequences)
//   core_agt      — Passive SPI core agent (monitors SCLK/MOSI/SS_n)
//   apb_sb        — APB scoreboard (PRDATA vs RAL mirror, IRQ, SS_n)
//   core_sb       — SPI core scoreboard (bit ordering, width, loopback)
//   cov           — Coverage collector
//   reg_model     — RAL register block
//   adapter       — APB ↔ RAL translation
//   predictor     — Keeps RAL mirror in sync from passive monitor stream
//
// Why two agents and NOT three:
//   - The APB agent drives and monitors the external APB bus
//   - The SPI core agent passively monitors the resulting SPI wire activity
//   - A separate regfile passive agent would be redundant — the APB agent
//     already sees everything that enters and exits the regfile
// =============================================================================
package apb_env_pkg;
    import apb_config_obj_pkg::*;
    import apb_seq_item_pkg::*;
    import apb_sequencer_pkg::*;
    import apb_agent_pkg::*;
    import spi_core_agent_pkg::*;
    import apb_coverage_collector_pkg::*;
    import apb_scoreboard_pkg::*;
    import spi_core_scoreboard_pkg::*;
    import spi_reg_block_pkg::*;
    import spi_adapter_pkg::*;
    import uvm_pkg::*;
    `include "uvm_macros.svh"

    class apb_env extends uvm_env;
        `uvm_component_utils(apb_env)

        // ── Agents ────────────────────────────────────────────────────────
        apb_agent       apb_agt;   // ACTIVE  — drives APB bus via RAL
        spi_core_agent  core_agt;  // PASSIVE — observes SPI wire outputs

        // ── Scoreboards ───────────────────────────────────────────────────
        apb_scoreboard      apb_sb;   // R/W readback, IRQ, SS_n, PREADY
        spi_core_scoreboard core_sb;  // bit ordering, width, loopback

        // ── Coverage ──────────────────────────────────────────────────────
        apb_coverage_collector cov;

        // ── RAL ───────────────────────────────────────────────────────────
        spi_reg_block                    reg_model;
        spi_adapter                      adapter;
        uvm_reg_predictor #(apb_seq_item) predictor;

        // ── Config ────────────────────────────────────────────────────────
        apb_config_obj apb_cfg;

        function new(string name = "apb_env", uvm_component parent = null);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);

            // Get config object
            if (!uvm_config_db #(apb_config_obj)::get(this, "", "CFG", apb_cfg))
                `uvm_fatal("build_phase", "apb_env: CFG not found in config_db")

            // ── Build agents ──────────────────────────────────────────────
            apb_agt  = apb_agent     ::type_id::create("apb_agt",  this);
            core_agt = spi_core_agent::type_id::create("core_agt", this);

            // ── Build scoreboards ─────────────────────────────────────────
            apb_sb  = apb_scoreboard     ::type_id::create("apb_sb",  this);
            core_sb = spi_core_scoreboard::type_id::create("core_sb", this);

            // ── Build coverage ────────────────────────────────────────────
            cov = apb_coverage_collector::type_id::create("cov", this);

            // ── Build RAL model ───────────────────────────────────────────
            reg_model = spi_reg_block::type_id::create("reg_model");
            reg_model.build();
            reg_model.reset_model(); // initialise mirrors to spec reset values

            // ── Build RAL infrastructure ──────────────────────────────────
            adapter   = spi_adapter::type_id::create("adapter");
            predictor = uvm_reg_predictor #(apb_seq_item)::type_id::create("predictor", this);

            // ── Share reg_model via config_db so sequences can access it ──
            apb_cfg.reg_model = reg_model;
            uvm_config_db #(apb_config_obj)::set(this, "*", "CFG", apb_cfg);

            // Also set the reg_model directly so tests can find it by type
            uvm_config_db #(spi_reg_block)::set(this, "*", "REG_MODEL", reg_model);
        endfunction

        function void connect_phase(uvm_phase phase);
            super.connect_phase(phase);

            // ── RAL frontdoor: APB agent sequencer drives APB bus ─────────
            reg_model.apb_map.set_sequencer(apb_agt.sqr, adapter);

            // ── RAL predictor: keeps mirror in sync from monitor stream ───
            predictor.map     = reg_model.apb_map;
            predictor.adapter = adapter;
            apb_agt.agt_ap.connect(predictor.bus_in);

            // ── APB scoreboard connections ────────────────────────────────
            apb_agt.agt_ap.connect(apb_sb.sb_export);
            apb_sb.reg_model = reg_model;  // give scoreboard the RAL handle

            // ── SPI core scoreboard connections ───────────────────────────
            core_agt.agt_ap.connect(core_sb.sb_export);
            core_sb.reg_model = reg_model; // give scoreboard the RAL handle

            // ── Cross-scoreboard: APB SB notifies core SB on TX_DATA writes
            // This is done via a simple callback in the APB SB run_phase.
            // The APB scoreboard holds a handle to core_sb for this.
            apb_sb.core_sb_handle = core_sb;

            // ── Coverage ─────────────────────────────────────────────────
            apb_agt.agt_ap.connect(cov.cov_export);
            cov.apb_internal_vif = apb_cfg.apb_internal_vif;
        endfunction
    endclass
endpackage