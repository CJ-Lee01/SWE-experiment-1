param([ValidateSet("spec","harness","verdict")]$phase)
$ErrorActionPreference="Stop"
Set-Location "$PSScriptRoot/blind"
if(Test-Path "$phase.md"){throw "Existing response"}
$prompt=Get-Content "$phase.txt" -Raw
$result=pi --model deepseek/deepseek-flash --no-session --no-tools --no-extensions --no-skills --no-prompt-templates --no-context-files -p $prompt
if($LASTEXITCODE -or !$result){throw "Pi failed"}
$result | Set-Content "$phase.md"
Get-FileHash "$phase.md" | Select-Object -ExpandProperty Hash
$result
