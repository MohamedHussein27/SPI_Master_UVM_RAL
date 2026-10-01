onerror {resume}
quietly WaveActivateNextPane {} 0
add wave -noupdate -divider {APB Physical Bus}
add wave -noupdate /tb_top/apbif/PCLK
add wave -noupdate /tb_top/apbif/PRESETn
add wave -noupdate /tb_top/apbif/PSEL
add wave -noupdate /tb_top/apbif/PENABLE
add wave -noupdate /tb_top/apbif/PWRITE
add wave -noupdate /tb_top/apbif/PADDR
add wave -noupdate /tb_top/apbif/PWDATA
add wave -noupdate -radix decimal /tb_top/apbif/PRDATA
add wave -noupdate /tb_top/apbif/PREADY
add wave -noupdate /tb_top/apbif/PSLVERR
add wave -noupdate /tb_top/apbif/cfg_en
add wave -noupdate /tb_top/apbif/cfg_mstr
add wave -noupdate /tb_top/apbif/cfg_mode
add wave -noupdate /tb_top/apbif/cfg_lsb_first
add wave -noupdate /tb_top/apbif/cfg_loopback
add wave -noupdate /tb_top/apbif/cfg_width
add wave -noupdate /tb_top/apbif/cfg_clk_div
add wave -noupdate /tb_top/apbif/cfg_delay
add wave -noupdate /tb_top/apbif/SS_n
add wave -noupdate /tb_top/apbif/tx_word
add wave -noupdate /tb_top/apbif/tx_empty
add wave -noupdate /tb_top/apbif/tx_pop
add wave -noupdate /tb_top/apbif/rx_push_valid
add wave -noupdate /tb_top/apbif/rx_push_data
add wave -noupdate /tb_top/apbif/busy_in
add wave -noupdate /tb_top/apbif/transfer_done_pulse
add wave -noupdate /tb_top/apbif/IRQ
add wave -noupdate -divider {SPI Physical Bus}
add wave -noupdate /tb_top/spiif/PCLK
add wave -noupdate /tb_top/spiif/PRESETn
add wave -noupdate /tb_top/spiif/SCLK
add wave -noupdate /tb_top/spiif/MOSI
add wave -noupdate /tb_top/spiif/MISO
add wave -noupdate /tb_top/spiif/cfg_en
add wave -noupdate /tb_top/spiif/cfg_mstr
add wave -noupdate /tb_top/spiif/cfg_mode
add wave -noupdate /tb_top/spiif/cfg_lsb_first
add wave -noupdate /tb_top/spiif/cfg_loopback
add wave -noupdate /tb_top/spiif/cfg_width
add wave -noupdate /tb_top/spiif/cfg_clk_div
add wave -noupdate /tb_top/spiif/cfg_delay
add wave -noupdate /tb_top/spiif/ss_n_drive
add wave -noupdate /tb_top/spiif/tx_word
add wave -noupdate /tb_top/spiif/tx_empty
add wave -noupdate /tb_top/spiif/tx_pop
add wave -noupdate /tb_top/spiif/rx_push_valid
add wave -noupdate /tb_top/spiif/rx_push_data
add wave -noupdate /tb_top/spiif/busy
add wave -noupdate /tb_top/spiif/transfer_done_pulse
add wave -noupdate -divider {DUT: RegFile - Config & Status}
add wave -noupdate -radix hexadecimal /tb_top/u_dut/u_regfile/ctrl_word
add wave -noupdate -radix hexadecimal /tb_top/u_dut/u_regfile/ss_ctrl_word
add wave -noupdate -radix hexadecimal /tb_top/u_dut/u_regfile/clk_div_word
add wave -noupdate -radix hexadecimal /tb_top/u_dut/u_regfile/delay_word
add wave -noupdate -radix hexadecimal /tb_top/u_dut/u_regfile/status_word
add wave -noupdate -radix hexadecimal /tb_top/u_dut/u_regfile/int_en_word
add wave -noupdate -radix hexadecimal /tb_top/u_dut/u_regfile/int_stat_word
add wave -noupdate -divider {DUT: RegFile - FIFOs}
add wave -noupdate -radix hexadecimal /tb_top/u_dut/u_regfile/tx_word
add wave -noupdate -radix hexadecimal /tb_top/u_dut/u_regfile/rx_push_data
add wave -noupdate -divider {DUT: SPI Core Internals}
add wave -noupdate /tb_top/u_dut/u_core/state
add wave -noupdate -radix hexadecimal /tb_top/u_dut/u_core/sh_tx
add wave -noupdate -radix hexadecimal /tb_top/u_dut/u_core/sh_rx
add wave -noupdate -radix unsigned /tb_top/u_dut/u_core/bit_cnt
add wave -noupdate /tb_top/u_dut/u_core/PCLK
add wave -noupdate /tb_top/u_dut/u_core/PRESETn
add wave -noupdate /tb_top/u_dut/u_core/cfg_en
add wave -noupdate /tb_top/u_dut/u_core/cfg_mstr
add wave -noupdate /tb_top/u_dut/u_core/cfg_mode
add wave -noupdate /tb_top/u_dut/u_core/cfg_lsb_first
add wave -noupdate /tb_top/u_dut/u_core/cfg_loopback
add wave -noupdate /tb_top/u_dut/u_core/cfg_width
add wave -noupdate /tb_top/u_dut/u_core/cfg_clk_div
add wave -noupdate /tb_top/u_dut/u_core/cfg_delay
add wave -noupdate /tb_top/u_dut/u_core/ss_n_drive
add wave -noupdate /tb_top/u_dut/u_core/tx_word
add wave -noupdate /tb_top/u_dut/u_core/tx_empty
add wave -noupdate /tb_top/u_dut/u_core/tx_pop
add wave -noupdate /tb_top/u_dut/u_core/rx_push_valid
add wave -noupdate /tb_top/u_dut/u_core/rx_push_data
add wave -noupdate /tb_top/u_dut/u_core/busy
add wave -noupdate /tb_top/u_dut/u_core/transfer_done_pulse
add wave -noupdate /tb_top/u_dut/u_core/SCLK
add wave -noupdate /tb_top/u_dut/u_core/MOSI
add wave -noupdate /tb_top/u_dut/u_core/MISO
add wave -noupdate /tb_top/u_dut/u_core/state
add wave -noupdate /tb_top/u_dut/u_core/xfer_mode
add wave -noupdate /tb_top/u_dut/u_core/xfer_lsb_first
add wave -noupdate /tb_top/u_dut/u_core/xfer_width
add wave -noupdate /tb_top/u_dut/u_core/xfer_div
add wave -noupdate /tb_top/u_dut/u_core/sh_tx
add wave -noupdate /tb_top/u_dut/u_core/sh_rx
add wave -noupdate /tb_top/u_dut/u_core/bit_cnt
add wave -noupdate /tb_top/u_dut/u_core/sclk_cnt
add wave -noupdate /tb_top/u_dut/u_core/gap_cnt
add wave -noupdate /tb_top/u_dut/u_core/sclk_phase
add wave -noupdate /tb_top/u_dut/u_core/width_bits
add wave -noupdate /tb_top/u_dut/u_core/cpol
add wave -noupdate /tb_top/u_dut/u_core/cpha
add wave -noupdate /tb_top/u_dut/u_core/half_period
add wave -noupdate /tb_top/u_dut/u_core/miso_eff
TreeUpdate [SetDefaultTree]
WaveRestoreCursors {{Cursor 1} {155000 ps} 0}
quietly wave cursor active 1
configure wave -namecolwidth 258
configure wave -valuecolwidth 100
configure wave -justifyvalue left
configure wave -signalnamewidth 0
configure wave -snapdistance 10
configure wave -datasetprefix 0
configure wave -rowmargin 4
configure wave -childrowmargin 2
configure wave -gridoffset 0
configure wave -gridperiod 1
configure wave -griddelta 40
configure wave -timeline 0
configure wave -timelineunits ps
update
WaveRestoreZoom {0 ps} {545951 ps}
