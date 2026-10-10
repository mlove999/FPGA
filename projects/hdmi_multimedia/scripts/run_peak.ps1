param([string]$Python='python',[string]$SimBin='E:/vivado2023.2/Vivado/2023.2/bin')
$ErrorActionPreference='Stop'
$taskRoot=(& $Python (Join-Path $PSScriptRoot 'prepare_workspace.py') | Select-Object -Last 1)
if($LASTEXITCODE -ne 0){throw 'Peak staging failed'}
$simDir=Join-Path $taskRoot 'build/sim_peak'
New-Item -ItemType Directory -Force -Path $simDir | Out-Null
& $Python (Join-Path $taskRoot 'scripts/snapshot_inputs.py') peak
if($LASTEXITCODE -ne 0){throw 'Peak test snapshot failed'}
Push-Location $simDir
try {
    & "$simBin/xvlog.bat" -sv "$taskRoot/rtl/framebuffer/m0_cube_reader.v" "$taskRoot/rtl/control/m0_cube_geometry.v" "$taskRoot/rtl/video/video_delay.v" "$taskRoot/ip/read_fifo/afifo_32_16_256.v" "$taskRoot/tb/tb_cube_peak.sv"
    if($LASTEXITCODE -ne 0){throw 'Peak xvlog failed'}
    & "$simBin/xelab.bat" tb_cube_peak -s tb_cube_peak
    if($LASTEXITCODE -ne 0){throw 'Peak xelab failed'}
    & "$simBin/xsim.bat" tb_cube_peak -runall -log tb_cube_peak.log
    if($LASTEXITCODE -ne 0){throw 'Peak xsim failed'}
    if(Select-String -Path tb_cube_peak.log -Pattern 'Fatal:|FATAL|ERROR:'){throw 'Peak assertion failed'}
    if(!(Select-String -Path tb_cube_peak.log -Pattern '^PASS cube peak throughput:')){throw 'Missing peak completion'}
} finally {Pop-Location}

