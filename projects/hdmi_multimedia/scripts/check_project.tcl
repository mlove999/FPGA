set root [file normalize [file join [file dirname [info script]] ..]]
cd [file join $root project]
open_project [file join $root project m0_player.al]
puts "STRUCTURED_PROJECT_OPENED"
close_project
puts "STRUCTURED_PROJECT_CLOSED"
exit
