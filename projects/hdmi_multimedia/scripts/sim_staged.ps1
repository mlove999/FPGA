$ErrorActionPreference='Stop'
$taskRoot=Split-Path -Parent $PSScriptRoot
$simBin='E:/vivado2023.2/Vivado/2023.2/bin'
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
        "$taskRoot/tb/tb_audio_video.sv",
        "$taskRoot/tb/tb_commit.sv",
        "$taskRoot/tb/tb_control.sv",
        "$taskRoot/tb/tb_spi.sv",
        "$taskRoot/tb/tb_fat32.sv"
    )
    & "$simBin/xvlog.bat" -sv @sources
    if($LASTEXITCODE -ne 0){throw 'xvlog failed'}
    foreach($test in @('tb_audio_video','tb_commit','tb_control','tb_spi','tb_fat32','tb_fat32_mbr',
        'tb_fat32_bad_bpb','tb_fat32_bad_bmp','tb_fat32_short_sector','tb_fat32_timeout','tb_fat32_short_chain')) {
        & "$simBin/xelab.bat" $test -s $test
        if($LASTEXITCODE -ne 0){throw "xelab failed: $test"}
        & "$simBin/xsim.bat" $test -runall -log "$test.log"
        if($LASTEXITCODE -ne 0){throw "xsim failed: $test"}
        if(!(Select-String -Path "$test.log" -Pattern '^PASS ')){throw "Missing PASS: $test"}
    }
} finally {Pop-Location}
