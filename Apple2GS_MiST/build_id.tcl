set buildDate [ clock format [ clock seconds ] -format %y%m%d ]
set buildTime [ clock format [ clock seconds ] -format %H%M%S ]
set outputFile [open "build_id.v" "w"]
puts $outputFile "`define BUILD_DATE \"$buildDate\""
puts $outputFile "`define BUILD_TIME \"$buildTime\""
puts $outputFile "`define BUILD_VERSION \"mist-0.1\""
close $outputFile
