package spi_seq_pkg;
    import uvm_pkg::*;
    import spi_reg_pkg::*;
    import spi_reg_block_pkg::*;
    `include "uvm_macros.svh"

    class spi_main_seq extends uvm_reg_sequence;
        `uvm_object_utils(spi_main_seq)
        
        // Handle to the Register Block
        spi_reg_block  reg_model;

        // Variables for RAL operations
        uvm_status_e   status;
        uvm_reg_data_t rdata;
        uvm_reg_data_t mirrored_data;

        function new(string name = "spi_main_seq");
            super.new(name);
        endfunction

        task body();
            if (reg_model == null) begin
                `uvm_fatal("SPI_SEQ", "Register model handle is null. Please assign it before starting the sequence.")
            end

            `uvm_info("SPI_SEQ", "Starting SPI Main Sequence...", UVM_LOW)

            // =================================================================
            // 1. INITIALIZATION & CONFIGURATION
            // =================================================================
            
            // FRONTDOOR: Write to CLK_DIV (DIV = 3 -> SCLK = PCLK/8)
            reg_model.CLK_DIV.write(status, 32'h0000_0003, UVM_FRONTDOOR);
            assert (status == UVM_IS_OK) else `uvm_error("SPI_SEQ", "Frontdoor write to CLK_DIV failed");

            // BACKDOOR (Commented): Poke the CLK_DIV directly into the RTL flip-flop
            // reg_model.CLK_DIV.poke(status, 32'h0000_0003);
            // assert (status == UVM_IS_OK) else `uvm_error("SPI_SEQ", "Backdoor poke to CLK_DIV failed");

            // RAL SET & UPDATE: Configure CTRL register
            // set() updates the desired value in the UVM model, update() sends it to the bus
            reg_model.CTRL.set(32'h0000_0043); // EN=1, MSTR=1, WIDTH=16b (01 in bits 7:6)
            reg_model.CTRL.update(status, UVM_FRONTDOOR);
            assert (status == UVM_IS_OK) else `uvm_error("SPI_SEQ", "Frontdoor update to CTRL failed");

            // FRONTDOOR: Assert Slave Select 0
            reg_model.SS_CTRL.write(status, 32'h0000_0001, UVM_FRONTDOOR);
            
            // =================================================================
            // 2. DATA TRANSFER
            // =================================================================

            // FRONTDOOR: Push data into the TX FIFO
            `uvm_info("SPI_SEQ", "Pushing data to TX_DATA...", UVM_LOW)
            reg_model.TX_DATA.write(status, 32'h0000_A5A5, UVM_FRONTDOOR);

            // =================================================================
            // 3. POLLING STATUS
            // =================================================================
            
            `uvm_info("SPI_SEQ", "Polling STATUS register until BUSY == 0 and TX_EMPTY == 1...", UVM_LOW)
            do begin
                // FRONTDOOR: Physically read the status register via APB
                reg_model.STATUS.read(status, rdata, UVM_FRONTDOOR);
                
                // BACKDOOR (Commented): Peek the status register in 0 simulation time
                // reg_model.STATUS.peek(status, rdata);
                
            // Check bit 0 (BUSY) and bit 2 (TX_EMPTY) based on the spec
            end while ((rdata[0] == 1'b1) || (rdata[2] == 1'b0));

            `uvm_info("SPI_SEQ", "Transfer complete. TX FIFO is empty and core is idle.", UVM_LOW)

            // =================================================================
            // 4. RECEIVING DATA & CHECKING MIRRORS
            // =================================================================

            // FRONTDOOR: Pop data from the RX FIFO
            reg_model.RX_DATA.read(status, rdata, UVM_FRONTDOOR);
            `uvm_info("SPI_SEQ", $sformatf("Read data from RX_DATA: 0x%08h", rdata), UVM_LOW)

            // FRONTDOOR: Deassert Slave Select
            reg_model.SS_CTRL.write(status, 32'h0000_0000, UVM_FRONTDOOR);

            // Check the mirrored value of the CTRL register just to demonstrate get_mirrored_value()
            mirrored_data = reg_model.CTRL.get_mirrored_value();
            `uvm_info("SPI_SEQ", $sformatf("Current Mirrored CTRL value: 0x%08h", mirrored_data), UVM_LOW)

            `uvm_info("SPI_SEQ", "SPI Main Sequence Finished.", UVM_LOW)
        endtask
    endclass
endpackage