# Run from the DE2_115_SOPC_Test_XstA directory in ModelSim-Altera.
catch {quit -sim}
if {[file tail [pwd]] eq "dct_sim"} {cd ..}
onerror {abort}
file mkdir dct_sim
cd dct_sim
if {![file isdirectory work]} {vlib work}
vmap work work

# The generated simulation footer includes libraries from the original PC.
# Compile the system itself and load the installed ModelSim libraries instead.
set input_file [open ../NiosSystem.v r]
quietly set system_rtl [read $input_file]
close $input_file
set footer [string first {// <ALTERA_NOTE> CODE INSERTED BETWEEN HERE} $system_rtl]
if {$footer < 0} {error "NiosSystem.v simulation footer not found"}
set output_file [open NiosSystem_rtl.v w]
puts $output_file [string range $system_rtl 0 [expr {$footer - 1}]]
close $output_file

foreach data_file [glob ../NiosSystem_sim/cpu_0_*.dat] {
    file copy -force $data_file .
}
foreach port {jtag_uart_0_input uart_0_input_data} {
    set channel [open ${port}_mutex.dat w]
    puts $channel 0
    close $channel
}

# elf2hex emits word addresses and 32-bit words in the order stored in RAM.
set hex_file [open ../onchip_memory2_0.hex r]
set dat_file [open dct_program.dat w]
while {[gets $hex_file line] >= 0} {
    if {[string range $line 7 8] eq "00"} {
        puts $dat_file "@[string range $line 3 6]"
        foreach word [regexp -all -inline {[0-9A-Fa-f]{8}} [string range $line 9 end-2]] {
            puts $dat_file $word
        }
    }
}
close $hex_file
close $dat_file

# Nios II 11.0 uses altsyncram parameters missing in ModelSim 6.5b's library.
vlog -quiet C:/altera/11.0sp1/quartus/eda/sim_lib/altera_mf.v
vlog ../dct_sopc_0.v
vlog NiosSystem_rtl.v ../timer_0.v ../sysid.v ../cpu_0_test_bench.v ../cpu_0_mult_cell.v ../cpu_0_oci_test_bench.v ../cpu_0_jtag_debug_module_tck.v ../cpu_0_jtag_debug_module_sysclk.v ../cpu_0_jtag_debug_module_wrapper.v ../cpu_0.vo ../sw.v ../uart_0.v ../Led.v ../jtag_uart_0.v ../onchip_memory2_0.v
set file_list [open ../../dct_top_level/dct_avalon_top.f r]
while {[gets $file_list filename] >= 0} {
    if {$filename ne ""} {vlog -sv ../../dct_top_level/$filename}
}
close $file_list
vlog ../rtl/altpll/altpll0_syn.v ../rtl/counter/lpm_counter0_syn.v
vlog -sv ../dct_sopc.sv ../de2_115_dct.sv ../tb_de2_115_dct.sv
vsim -t ps -onfinish stop -L work -L lpm_ver -L sgate_ver -L altera_ver -L cycloneive_ver work.tb_de2_115_dct
add wave /tb_de2_115_dct/* /tb_de2_115_dct/dut/* /tb_de2_115_dct/dut/u_nios/the_dct_sopc_0/* /tb_de2_115_dct/dut/u_nios/the_dct_sopc_0/dct_sopc_0/u_dct/*
run -all

