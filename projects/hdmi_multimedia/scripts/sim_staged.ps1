param([string]$SimBin='E:/vivado2023.2/Vivado/2023.2/bin')
$ErrorActionPreference='Stop'
$taskRoot=Split-Path -Parent $PSScriptRoot
if(!(Test-Path (Join-Path $SimBin 'xsim.bat'))){throw "XSim not found: $SimBin"}
if((Split-Path -Leaf (Split-Path -Parent $taskRoot)) -ne 'temp'){throw 'Run scripts/run_sim.ps1 to stage the formal project first'}
$simDir=Join-Path $taskRoot 'build/sim'
New-Item -ItemType Directory -Force -Path $simDir | Out-Null
Push-Location $simDir
try {
    $sources=@(
        "$taskRoot/rtl/audio/m0_audio.v",
        "$taskRoot/rtl/common/m0_reset_sync.v",
        "$taskRoot/rtl/input/m0_keyboard.v",
        "$taskRoot/rtl/control/m0_frame_commit.v",
        "$taskRoot/rtl/storage/m0_fat32_bmp.v",
        "$taskRoot/rtl/control/m0_player_control.v",
        "$taskRoot/rtl/input/key_press_debounce.v",
        "$taskRoot/rtl/storage/spi_master.v",
        "$taskRoot/rtl/video/video_rgb_to_axis_640x480.v",
        "$taskRoot/rtl/control/m0_cube_transition.v",
        "$taskRoot/rtl/control/m0_cube_geometry.v",
        "$taskRoot/rtl/framebuffer/m0_cube_reader.v",
        "$taskRoot/rtl/video/video_delay.v",
        "$taskRoot/rtl/video/video_timing_data.v",
        "$taskRoot/rtl/video/color_bar.v",
        "$taskRoot/ip/read_fifo/afifo_32_16_256.v",
        "$taskRoot/ip/write_fifo/afifo_16_32_256.v",
        "$taskRoot/rtl/framebuffer/frame_fifo_write.v",
        "$taskRoot/rtl/framebuffer/frame_read_write.v",
        "$taskRoot/tb/tb_cube_control.sv",
        "$taskRoot/tb/tb_cube_stream.sv",
        "$taskRoot/tb/tb_cube_live.sv",
        "$taskRoot/tb/tb_cube_stalls.sv",
        "$taskRoot/tb/tb_photo_invalid.sv",
        "$taskRoot/tb/tb_framebuffer_rw.sv",
        "$taskRoot/tb/tb_audio_video.sv",
        "$taskRoot/tb/tb_commit.sv",
        "$taskRoot/tb/tb_control.sv",
        "$taskRoot/tb/tb_control_busy.sv",
        "$taskRoot/tb/tb_spi.sv",
        "$taskRoot/tb/tb_fat32.sv"
    )
    & "$simBin/xvlog.bat" -sv @sources
    if($LASTEXITCODE -ne 0){throw 'xvlog failed'}
    foreach($test in @('tb_audio_video','tb_commit','tb_control','tb_spi','tb_fat32','tb_fat32_mbr',
        'tb_fat32_bad_bpb','tb_fat32_bad_bmp','tb_fat32_short_sector','tb_fat32_timeout','tb_fat32_short_chain','tb_cube_control','tb_cube_stream','tb_fat32_photo','tb_fat32_empty_photo','tb_control_busy','tb_photo_invalid','tb_framebuffer_rw','tb_cube_stalls','tb_cube_live')) {
        & "$simBin/xelab.bat" $test -s $test
        if($LASTEXITCODE -ne 0){throw "xelab failed: $test"}
        & "$simBin/xsim.bat" $test -runall -log "$test.log"
        if($LASTEXITCODE -ne 0){throw "xsim failed: $test"}
        if(Select-String -Path "$test.log" -Pattern 'Fatal:|FATAL|ERROR:'){throw "Assertion failed: $test"}
        if(!(Select-String -Path "$test.log" -Pattern '^PASS ')){throw "Missing PASS: $test"}
    }
} finally {Pop-Location}
