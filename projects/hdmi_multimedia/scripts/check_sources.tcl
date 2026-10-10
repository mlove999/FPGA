# Source/dependency migration smoke check; run from staged temp workspace.
set root [file normalize [file join [file dirname [info script]] ..]]
if {[file tail [file dirname $root]] ne "temp"} {error "Stage into temp before source checking"}
file mkdir [file join $root build source_check]
cd [file join $root build source_check]
import_device eagle_s20.db -package EG4S20BG256
source [file join $root scripts sources.tcl]
read_hdl -file [join $source_files " "] -top top
read_adc [file join $root constraints pin.adc]
read_sdc [file join $root constraints timing.sdc]
optimize_rtl
puts "FORMAL_SOURCE_CHECK_PASSED"
exit
