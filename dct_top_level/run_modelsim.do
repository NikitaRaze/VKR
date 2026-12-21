if {[info exists 1]} {
    set mode $1
} else {
    set mode two_frames
}

switch -exact -- $mode {
    two_frames {set tb tb_dct_avalon_st_two_frames}
    stream     {set tb tb_dct_avalon_st}
    memory     {set tb tb_dct_avalon_top}
    default    {error {Usage: do run_modelsim.do two_frames|stream|memory}}
}

onerror {abort}
catch {quit -sim}
if {![file isdirectory work]} {
    vlib work
}
vmap work work

if {$mode eq "memory"} {
    vlog -sv -f dct_avalon_top.f ${tb}.sv
} else {
    vlog -sv -f dct_avalon_st.f ${tb}.sv
}

vsim -onfinish stop -voptargs=+acc work.$tb
add wave -r /*
run -all
