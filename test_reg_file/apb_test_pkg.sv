package apb_test_pkg;
    import apb_base_test_pkg::*;
    import spi_seq_pkg::*;
    import spi_slave_seq_pkg::*;
    import apb_config_obj_pkg::*;
    import uvm_pkg::*;
    `include "uvm_macros.svh"

    class sanity_test extends apb_base_test;
        `uvm_component_utils(sanity_test)
        spi_main_transfer_seq main_seq;

        function new(string name="sanity_test", uvm_component parent=null);
            super.new(name,parent); 
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            main_seq = spi_main_transfer_seq::type_id::create("main_seq", this);
        endfunction

        task main_phase(uvm_phase phase);
            super.main_phase(phase); 
            phase.raise_objection(this);
            main_seq.start(env.apb_agt.sqr);
            phase.drop_objection(this); 
        endtask
    endclass

    class reg_reset_test extends apb_base_test;
        `uvm_component_utils(reg_reset_test)
        spi_reg_reset_check_seq reset_check_seq;

        function new(string name="reg_reset_test", uvm_component parent=null);
            super.new(name,parent); 
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            reset_check_seq = spi_reg_reset_check_seq::type_id::create("reset_check_seq", this);
        endfunction

        task main_phase(uvm_phase phase);
            super.main_phase(phase); 
            phase.raise_objection(this);
            reset_check_seq.start(env.apb_agt.sqr);
            phase.drop_objection(this); 
        endtask
    endclass

    class reg_readback_test extends apb_base_test;
        `uvm_component_utils(reg_readback_test)
        spi_rw_readback_seq readback_seq;

        function new(string name="reg_readback_test", uvm_component parent=null);
            super.new(name,parent); 
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            readback_seq = spi_rw_readback_seq::type_id::create("readback_seq", this);
        endfunction

        task main_phase(uvm_phase phase);
            super.main_phase(phase); 
            phase.raise_objection(this);
            readback_seq.start(env.apb_agt.sqr);
            phase.drop_objection(this); 
        endtask
    endclass

    class status_test extends apb_base_test;
        `uvm_component_utils(status_test)
        spi_status_check_seq status_seq;

        function new(string name="status_test", uvm_component parent=null);
            super.new(name,parent); 
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            status_seq = spi_status_check_seq::type_id::create("status_seq", this);
        endfunction

        task main_phase(uvm_phase phase);
            super.main_phase(phase); 
            phase.raise_objection(this);
            status_seq.start(env.apb_agt.sqr);
            phase.drop_objection(this); 
        endtask
    endclass

    class interrupt_test extends apb_base_test;
        `uvm_component_utils(interrupt_test)
        spi_int_stat_seq int_stat_seq;

        function new(string name="interrupt_test", uvm_component parent=null);
            super.new(name,parent); 
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            int_stat_seq = spi_int_stat_seq::type_id::create("int_stat_seq", this);
        endfunction

        task main_phase(uvm_phase phase);
            super.main_phase(phase); 
            phase.raise_objection(this);
            int_stat_seq.start(env.apb_agt.sqr);
            phase.drop_objection(this); 
        endtask
    endclass

    class fifo_test extends apb_base_test;
        `uvm_component_utils(fifo_test)
        spi_tx_rx_fifo_seq fifo_seq;

        function new(string name="fifo_test", uvm_component parent=null);
            super.new(name,parent); 
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            fifo_seq = spi_tx_rx_fifo_seq::type_id::create("fifo_seq", this);
        endfunction

        task main_phase(uvm_phase phase);
            super.main_phase(phase); 
            phase.raise_objection(this);
            fifo_seq.start(env.apb_agt.sqr);
            phase.drop_objection(this); 
        endtask
    endclass

    class en_flush_test extends apb_base_test;
        `uvm_component_utils(en_flush_test)
        spi_ctrl_en_flush_seq en_flush_seq;

        function new(string name="en_flush_test", uvm_component parent=null);
            super.new(name,parent); 
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            en_flush_seq = spi_ctrl_en_flush_seq::type_id::create("en_flush_seq", this);
        endfunction

        task main_phase(uvm_phase phase);
            super.main_phase(phase); 
            phase.raise_objection(this);
            en_flush_seq.start(env.apb_agt.sqr);
            phase.drop_objection(this); 
        endtask
    endclass
    class protocol_sweep_test extends apb_base_test;
        `uvm_component_utils(protocol_sweep_test)
        spi_protocol_sweep_seq sweep_seq;

        function new(string name="protocol_sweep_test", uvm_component parent=null);
            super.new(name,parent); 
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            sweep_seq = spi_protocol_sweep_seq::type_id::create("sweep_seq", this);
        endfunction

        task main_phase(uvm_phase phase);
            super.main_phase(phase); 
            phase.raise_objection(this);
            sweep_seq.start(env.apb_agt.sqr);
            phase.drop_objection(this); 
        endtask
    endclass

    class regression_test extends apb_base_test;
        `uvm_component_utils(regression_test)
        spi_reg_reset_check_seq reset_check_seq;
        spi_rw_readback_seq     readback_seq;
        spi_status_check_seq    status_seq;
        spi_int_stat_seq        int_stat_seq;
        spi_tx_rx_fifo_seq      fifo_seq;
        spi_ctrl_en_flush_seq   en_flush_seq;
        spi_main_transfer_seq   main_seq;

        function new(string name="regression_test", uvm_component parent=null);
            super.new(name,parent); 
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            reset_check_seq = spi_reg_reset_check_seq::type_id::create("reset_check_seq", this);
            readback_seq    = spi_rw_readback_seq::type_id::create("readback_seq", this);
            status_seq      = spi_status_check_seq::type_id::create("status_seq", this);
            int_stat_seq    = spi_int_stat_seq::type_id::create("int_stat_seq", this);
            fifo_seq        = spi_tx_rx_fifo_seq::type_id::create("fifo_seq", this);
            en_flush_seq    = spi_ctrl_en_flush_seq::type_id::create("en_flush_seq", this);
            main_seq        = spi_main_transfer_seq::type_id::create("main_seq", this);
        endfunction

        task main_phase(uvm_phase phase);
            super.main_phase(phase); 
            phase.raise_objection(this);
            // Assumes inherited reset_seq from apb_base_test is already built
            reset_check_seq.start(env.apb_agt.sqr); reset_seq.start(env.apb_agt.sqr);
            readback_seq   .start(env.apb_agt.sqr); reset_seq.start(env.apb_agt.sqr);
            status_seq     .start(env.apb_agt.sqr); reset_seq.start(env.apb_agt.sqr);
            int_stat_seq   .start(env.apb_agt.sqr); reset_seq.start(env.apb_agt.sqr);
            fifo_seq       .start(env.apb_agt.sqr); reset_seq.start(env.apb_agt.sqr);
            en_flush_seq   .start(env.apb_agt.sqr); reset_seq.start(env.apb_agt.sqr);
            main_seq       .start(env.apb_agt.sqr);
            phase.drop_objection(this); 
        endtask
    endclass

    class ral_hw_reset_test extends apb_base_test;
        `uvm_component_utils(ral_hw_reset_test)
        uvm_reg_hw_reset_seq hw_reset_seq;

        function new(string name="ral_hw_reset_test", uvm_component parent=null);
            super.new(name,parent); 
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            hw_reset_seq = uvm_reg_hw_reset_seq::type_id::create("hw_reset_seq", this);
        endfunction

        task main_phase(uvm_phase phase);
            super.main_phase(phase); 
            phase.raise_objection(this);
            hw_reset_seq.model = env.reg_model;
            hw_reset_seq.start(env.apb_agt.sqr);
            phase.drop_objection(this); 
        endtask
    endclass

    class backdoor_test extends apb_base_test;
        `uvm_component_utils(backdoor_test)
        spi_backdoor_seq bd_seq;

        function new(string name="backdoor_test", uvm_component parent=null);
            super.new(name,parent); 
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            bd_seq = spi_backdoor_seq::type_id::create("bd_seq", this);
        endfunction

        task main_phase(uvm_phase phase);
            super.main_phase(phase); 
            phase.raise_objection(this);
            bd_seq.start(env.apb_agt.sqr);
            phase.drop_objection(this); 
        endtask
    endclass

    // =========================================================================
    // spi_slave_loopback_test
    //
    // The only test in this file that flips spi_agent to UVM_ACTIVE. Every
    // other test relies on apb_base_test's default (spi_agent=UVM_PASSIVE,
    // CTRL.LOOPBACK=1 driven from the sequence side). This one runs the SPI
    // agent's driver/sequencer for real, with CTRL.LOOPBACK=0, so the master
    // receives whatever spi_slave_response_seq actually drives on MISO.
    // =========================================================================
    class spi_slave_loopback_test extends apb_base_test;
        `uvm_component_utils(spi_slave_loopback_test)
        spi_full_duplex_vseq      vseq;
        spi_slave_mode_transfer_seq master_seq;

        function new(string name="spi_slave_loopback_test", uvm_component parent=null);
            super.new(name,parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase); // env built, CFG set once with spi_agent=UVM_PASSIVE
            apb_cfg.spi_agent = UVM_ACTIVE; // flip it for this test only
            uvm_config_db #(apb_config_obj)::set(this, "*", "CFG", apb_cfg);

            master_seq = spi_slave_mode_transfer_seq::type_id::create("master_seq", this);
            vseq       = spi_full_duplex_vseq::type_id::create("vseq", this);
        endfunction

        task main_phase(uvm_phase phase);
            super.main_phase(phase);
            phase.raise_objection(this);

            vseq.master_seq = master_seq;
            vseq.start(env.v_sqr); // MUST be v_sqr — p_sequencer's $cast in
                                    // pre_body() requires exactly this type

            phase.drop_objection(this);
        endtask
    endclass

endpackage