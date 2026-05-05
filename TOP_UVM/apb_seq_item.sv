package apb_seq_item_pkg;
    import apb_shared_pkg::*;
    import uvm_pkg::*;
    `include "uvm_macros.svh"

    class apb_seq_item extends uvm_sequence_item;
        `uvm_object_utils(apb_seq_item)

        // apb constraints
        // inputs
        bit PCLK;
        rand bit PRESETn;
        rand bit PSEL;
        rand bit PENABLE;
        rand bit PWRITE;
        rand bit [7:0] PADDR;
        rand bit [31:0] PWDATA;

        // outputs
        bit [31:0] PRDATA;
        bit PREADY;
        bit PSLVERR;
        bit SCLK;
        bit MISO;
        bit MOSI;
        bit [3:0] SS_n;
        bit IRQ;
   

        function string convert2string();
            return $sformatf(
                "%s | APB: PRESETn=%0b PSEL=%0b PENABLE=%0b PWRITE=%0b PADDR=0x%0h PWDATA=0x%0h | RESP: PRDATA=0x%0h PREADY=%0b PSLVERR=%0b | SPI: SCLK=%0b MOSI=%0b MISO=%0b SS_n=0x%0h IRQ=%0b",
                super.convert2string(),
                PRESETn,
                PSEL,
                PENABLE,
                PWRITE,
                PADDR,
                PWDATA,
                PRDATA,
                PREADY,
                PSLVERR,
                SCLK,
                MOSI,
                MISO,
                SS_n,
                IRQ
            );
        endfunction

        function string convert2string_stimulus();
            return $sformatf(
                "%s | STIM: PRESETn=%0b PSEL=%0b PENABLE=%0b PWRITE=%0b PADDR=0x%0h PWDATA=0x%0h",
                super.convert2string(),
                PRESETn,
                PSEL,
                PENABLE,
                PWRITE,
                PADDR,
                PWDATA
            );
        endfunction


        // constraints
        constraint reset_con {
            PRESETn dist {0:/1, 1:/99};
        }

        constraint paddr_c {
            PADDR inside {
                8'h00, // CTRL
                8'h04, // STATUS (RO)
                8'h08, // TX_DATA (WO)
                8'h0C, // RX_DATA (RO)
                8'h10, // CLK_DIV
                8'h14, // SS_CTRL
                8'h18, // INT_EN
                8'h1C, // INT_STAT
                8'h20  // DELAY
            };
        }

        constraint ctrl_c {
            if (PADDR == 8'h00 && PWRITE) {

                // WIDTH ≠ 2'b11
                PWDATA[7:6] inside {2'b00, 2'b01, 2'b10};

                // Must be master
                PWDATA[1] == 1;

                // MODE valid (already 2 bits → always valid)
            }
        }

        constraint clk_div_c {
            if (PADDR == 8'h10 && PWRITE) {
                PWDATA[31:16] == 0;
            }
        }

        constraint ss_ctrl_c {
            if (PADDR == 8'h14 && PWRITE) {
                PWDATA[31:8] == 0; // reserved
            }
        }

        constraint int_en_c {
            if (PADDR == 8'h18 && PWRITE) {
                PWDATA[31:5] == 0;
            }
        }
        constraint int_stat_c {
            if (PADDR == 8'h1C && PWRITE) {
                PWDATA[31:5] == 0;
            }
        }
        constraint delay_c {
            if (PADDR == 8'h20 && PWRITE) {
                PWDATA[31:8] == 0;
            }
        }
    endclass
endpackage