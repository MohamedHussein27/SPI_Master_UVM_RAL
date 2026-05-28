package apb_seq_item_pkg;
    import apb_shared_pkg::*;
    import uvm_pkg::*;
    `include "uvm_macros.svh"

    class apb_seq_item extends uvm_sequence_item;
        `uvm_object_utils(apb_seq_item)

        bit        PCLK;
        rand bit   PRESETn;
        rand bit   PSEL;
        rand bit   PENABLE;
        rand bit   PWRITE;
        rand bit [7:0]  PADDR;
        rand bit [31:0] PWDATA;
        bit [31:0] PRDATA;
        bit        PREADY;
        bit        PSLVERR;
        bit        SCLK;
        bit        MISO;
        bit        MOSI;
        bit [3:0]  SS_n;
        bit        IRQ;

        constraint reset_con  { PRESETn dist {0:/1, 1:/99}; }
        constraint paddr_c    { PADDR inside {8'h00,8'h04,8'h08,8'h0C,8'h10,8'h14,8'h18,8'h1C,8'h20}; }
        constraint ctrl_c     { if (PADDR==8'h00 && PWRITE) { PWDATA[7:6] inside {2'b00,2'b01,2'b10}; PWDATA[1]==1; } }
        constraint clk_div_c  { if (PADDR==8'h10 && PWRITE) PWDATA[31:16]==0; }
        constraint ss_ctrl_c  { if (PADDR==8'h14 && PWRITE) PWDATA[31:8]==0;  }
        constraint int_en_c   { if (PADDR==8'h18 && PWRITE) PWDATA[31:5]==0;  }
        constraint int_stat_c { if (PADDR==8'h1C && PWRITE) PWDATA[31:5]==0;  }
        constraint delay_c    { if (PADDR==8'h20 && PWRITE) PWDATA[31:8]==0;  }

        function new(string name="apb_seq_item");
            super.new(name);
        endfunction

        function string convert2string();
            return $sformatf(
                "%s | PRESETn=%0b PSEL=%0b PENABLE=%0b PWRITE=%0b PADDR=0x%02h PWDATA=0x%08h | PRDATA=0x%08h PREADY=%0b PSLVERR=%0b SS_n=%04b IRQ=%0b",
                super.convert2string(), PRESETn,PSEL,PENABLE,PWRITE,PADDR,PWDATA,
                PRDATA,PREADY,PSLVERR,SS_n,IRQ);
        endfunction

        function string convert2string_stimulus();
            return $sformatf(
                "%s | STIM: PRESETn=%0b PSEL=%0b PENABLE=%0b PWRITE=%0b PADDR=0x%02h PWDATA=0x%08h",
                super.convert2string(), PRESETn,PSEL,PENABLE,PWRITE,PADDR,PWDATA);
        endfunction
    endclass
endpackage
