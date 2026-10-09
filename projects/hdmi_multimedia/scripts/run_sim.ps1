param([string]$Python='C:/Users/ljy/.cache/codex-runtimes/codex-primary-runtime/dependencies/python/python.exe')
$ErrorActionPreference='Stop'
$taskRoot=Split-Path -Parent $PSScriptRoot
$workRoot=(& $Python (Join-Path $PSScriptRoot 'prepare_workspace.py') | Select-Object -Last 1)
if($LASTEXITCODE -ne 0){throw 'Source staging failed'}
& (Join-Path $workRoot 'scripts/sim_staged.ps1') *> (Join-Path $workRoot 'reports/sim_run.log')
if($LASTEXITCODE -ne 0){throw "Simulation failed: $workRoot/reports/sim_run.log"}
Write-Output "Simulation passed; logs: $workRoot/reports/sim_run.log"
