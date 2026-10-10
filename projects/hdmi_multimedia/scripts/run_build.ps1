param(
    [ValidateSet('player')][string]$Kind='player',
    [string]$TdHome=$env:ANLOGIC_TD_HOME,
    [string]$Python='python'
)
$ErrorActionPreference='Stop'
if(!$TdHome){$TdHome='E:/Anlogic/TD6.2.1'}
$taskRoot=Split-Path -Parent $PSScriptRoot
$workRoot=(& $Python (Join-Path $PSScriptRoot 'prepare_workspace.py') | Select-Object -Last 1)
if($LASTEXITCODE -ne 0){throw 'Source staging failed'}
& $Python (Join-Path $workRoot 'scripts/snapshot_inputs.py') build
if($LASTEXITCODE -ne 0){throw 'Build input snapshot failed'}
& $Python (Join-Path $workRoot 'scripts/check_layout.py')
if($LASTEXITCODE -ne 0){throw 'Project dependency/top check failed'}
$tool=Join-Path $TdHome 'bin/td_commands_prompt.exe'
if(!(Test-Path -LiteralPath $tool)){throw "TD not found: $tool"}
$script=(Join-Path $workRoot 'scripts/build_project.tcl').Replace('\','/')
$log=Join-Path $workRoot "reports/build_$Kind.log"
"set build_kind $Kind`nsource {$script}" | & $tool *> $log
if(!(Select-String -LiteralPath $log -Pattern '^M0_PROJECT_BITSTREAM_FINISHED')){throw "TD failed: $log"}
$status=Get-Content -Raw -LiteralPath (Join-Path $workRoot "build/$Kind/m0_${Kind}_phy.ts")
$match=[regex]::Match($status,'SWNS:\s*(-?[\d.]+)ns.*\r?\nHWNS:\s*(-?[\d.]+)ns')
if(!$match.Success){throw 'Timing report missing'}
if([double]$match.Groups[1].Value -lt 0 -or [double]$match.Groups[2].Value -lt 0){throw "Setup/hold failed: $status"}
Write-Output "Build complete in $workRoot. Release bits in projects are not overwritten."
