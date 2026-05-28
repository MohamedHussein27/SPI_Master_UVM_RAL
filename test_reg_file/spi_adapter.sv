package spi_adapter_pkg;
    import uvm_pkg::*;
    import apb_seq_item_pkg::*; // Assuming your APB sequence item package name
    `include "uvm_macros.svh"

    class spi_adapter extends uvm_reg_adapter;
        `uvm_object_utils(spi_adapter)

        function new(string name = "spi_adapter");
            super.new(name);
            supports_byte_enable = 0; // APB accesses here are strictly 32-bit
            provides_responses   = 0; 
        endfunction

        virtual function uvm_sequence_item reg2bus(const ref uvm_reg_bus_op rw);
            apb_seq_item apb_seq = apb_seq_item::type_id::create("apb_seq");
            
            apb_seq.PADDR = rw.addr;
            if (rw.kind == UVM_WRITE) begin
                apb_seq.PWRITE = 1'b1;
                apb_seq.PWDATA = rw.data;
                apb_seq.PRESETn = 1'b1; // Assuming active low reset is not asserted during normal operation
                `uvm_info("wrtinig kind", $sformatf("address = %0h...... data = %0h", apb_seq.PADDR, apb_seq.PWDATA), UVM_MEDIUM)
            end else begin
                apb_seq.PWRITE = 1'b0;
                apb_seq.PWDATA = 32'h0; 
                apb_seq.PRESETn = 1'b1; // Assuming active low reset is not asserted during normal operation
                `uvm_info("reading kind", $sformatf("address = %0h...... data = %0h", apb_seq.PADDR, apb_seq.PRDATA), UVM_MEDIUM)
            end
            return apb_seq;
        endfunction

        virtual function void bus2reg(uvm_sequence_item bus_item, ref uvm_reg_bus_op rw);
            apb_seq_item apb_seq;
            if (!$cast(apb_seq, bus_item)) begin
                `uvm_fatal("ADAPTER", "Failed to cast bus_item to apb_seq_item")
            end
            
            rw.kind   = (apb_seq.PWRITE) ? UVM_WRITE : UVM_READ;
            rw.addr   = apb_seq.PADDR;
            rw.data   = (apb_seq.PWRITE) ? apb_seq.PWDATA : apb_seq.PRDATA;
            `uvm_info("from predictor kind", $sformatf("address = %0h...... data = %0h", rw.addr, rw.data), UVM_MEDIUM)
            rw.status = UVM_IS_OK; // Zero-wait state, PSLVERR tied to 0 
        endfunction   
    endclass
endpackage