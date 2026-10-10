param([string]$Python='python',[string]$SimBin='E:/vivado2023.2/Vivado/2023.2/bin')
$ErrorActionPreference='Stop'
$root=(& $Python (Join-Path $PSScriptRoot 'prepare_workspace.py') | Select-Object -Last 1)
if($LASTEXITCODE -ne 0){throw 'BL4 staging failed'}
$bin=$SimBin;$dir="$root/build/bl4_fixed";$reader="$root/rtl/framebuffer/m0_cube_reader.v"
& $Python (Join-Path $root 'scripts/snapshot_inputs.py') bl4
if($LASTEXITCODE -ne 0){throw 'BL4 snapshot failed'}
New-Item -ItemType Directory -Force $dir | Out-Null
Push-Location $dir
try{
& "$bin/xvlog.bat" -sv $reader "$root/rtl/control/m0_cube_geometry.v" "$root/rtl/video/video_delay.v" "$root/ip/read_fifo/afifo_32_16_256.v" "$root/tb/tb_cube_bl4.sv"
if($LASTEXITCODE){throw 'xvlog'}
& "$bin/xelab.bat" tb_cube_bl4 -s tb_cube_bl4
if($LASTEXITCODE){throw 'xelab'}
& "$bin/xsim.bat" tb_cube_bl4 -runall -log tb_cube_bl4.log
if($LASTEXITCODE -ne 0){throw 'BL4 xsim failed'}
if(Select-String tb_cube_bl4.log -Pattern 'Fatal:|FATAL|ERROR:'){throw 'BL4 assertion failed'}
if(!(Select-String tb_cube_bl4.log -Pattern '^PASS cube BL4:')){throw 'Missing BL4 completion'}
}finally{Pop-Location}
