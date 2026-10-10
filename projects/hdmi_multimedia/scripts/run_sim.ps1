param([string]$Python='python',[string]$SimBin='E:/vivado2023.2/Vivado/2023.2/bin')
$ErrorActionPreference='Stop'
$taskRoot=Split-Path -Parent $PSScriptRoot
$workRoot=(& $Python (Join-Path $PSScriptRoot 'prepare_workspace.py') | Select-Object -Last 1)
if($LASTEXITCODE -ne 0){throw 'Source staging failed'}
& $Python (Join-Path $workRoot 'scripts/snapshot_inputs.py') sim
if($LASTEXITCODE -ne 0){throw 'Simulation input snapshot failed'}
& (Join-Path $workRoot 'scripts/sim_staged.ps1') -SimBin $SimBin *> (Join-Path $workRoot 'reports/sim_run.log')
if($LASTEXITCODE -ne 0){throw "Simulation failed: $workRoot/reports/sim_run.log"}
& (Join-Path $workRoot 'scripts/run_peak.ps1') -SimBin $SimBin -Python $Python *> (Join-Path $workRoot 'reports/peak_run.log')
if($LASTEXITCODE -ne 0){throw "Peak simulation failed: $workRoot/reports/peak_run.log"}
& (Join-Path $workRoot 'scripts/run_bl4.ps1') -SimBin $SimBin -Python $Python *> (Join-Path $workRoot 'reports/bl4_fixed.log')
if($LASTEXITCODE -ne 0){throw "BL4 simulation failed: $workRoot/reports/bl4_fixed.log"}
Write-Output "Simulation passed; logs: $workRoot/reports/sim_run.log"
