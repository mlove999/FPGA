# Single-run official Tcl flow: all outputs stay in candidate/build/player.
set root [file normalize [file join [file dirname [info script]] ..]]
if {[file tail [file dirname $root]] ne "temp"} {error "Use scripts/run_build.ps1 to prepare a temp workspace first"}
if {![info exists build_kind]} {set build_kind player}
if {$build_kind eq "diagnostic"} {set build_top top_diag} else {set build_top top}
set prefix m0_$build_kind
file mkdir [file join $root build $build_kind]
cd [file join $root build $build_kind]
import_device eagle_s20.db -package EG4S20BG256
cd [file join $root project]
open_project -single_run [file join $root project m0_player.al]
elaborate -top top
cd [file join $root build $build_kind]
read_adc [file join $root constraints pin.adc]
read_sdc [file join $root constraints timing.sdc]
optimize_rtl
optimize_gate
legalize_phy_inst
read_sdc [file join $root constraints timing.sdc]
if {$build_kind eq "player"} {source [file join $root scripts io_timing.tcl]}
export_db ${prefix}_gate.db
report_area -file ${prefix}_gate.area
place
route
update_timing -mode final
report_timing_summary -file ${prefix}_pr.timing
report_timing_status -file ${prefix}_phy.ts
report_timing_exception -file ${prefix}_exception.timing
report_timing_ignored -file ${prefix}_ignored.timing
report_clock_intersection -file ${prefix}_clock_intersection.rpt
report_area -io_info -file ${prefix}_phy.area
export_db ${prefix}_pr.db
bitgen -bit ${prefix}.bit
puts "M0_PROJECT_BITSTREAM_FINISHED"
exit
