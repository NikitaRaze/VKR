catch {quit -sim}
if {![file isdirectory work]} {
    vlib work
}
vmap work work

vlog -sv ../rtl/dct8_1d_pipeline.sv ../rtl/parallel_transpose_8x8.sv ../rtl/top_2d_dct_8x8.sv tb_top_2d_dct_8x8.sv

if {[info exists 1]} {
    set prefix $1
    if {![file exists "${prefix}_input.txt"] && [file exists "../test_data/${prefix}_input.txt"]} {
        set prefix "../test_data/$prefix"
    }
    vsim -wlf vsim.wlf -onfinish stop work.tb_top_2d_dct_8x8 "+DCT_IMAGE=$prefix"
} else {
    vsim -wlf vsim.wlf -onfinish stop work.tb_top_2d_dct_8x8
}

add wave -r /*
run -all
