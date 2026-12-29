[CmdletBinding(SupportsShouldProcess)]
param()
$ErrorActionPreference='Stop'
$path=Join-Path $HOME '.wslconfig'
if (!(Test-Path -LiteralPath $path)) { Write-Output 'Already using defaults.'; return }
$expected="[wsl2]`r`nmemory=24GB`r`nswap=16GB`r`n"
if ([IO.File]::ReadAllText($path) -cne $expected) {throw 'WSL settings have changed. Review the file manually to preserve later edits.'}
if ($PSCmdlet.ShouldProcess($path,'Archive this configuration and shut down all WSL distributions to restore defaults')) {
    $archive="$path.rattle-$([guid]::NewGuid()).disabled"
    [IO.File]::Move($path,$archive)
    Write-Output "Configuration archived at $archive"
    wsl.exe --shutdown
    if ($LASTEXITCODE) {throw 'Restart WSL manually to apply defaults.'}
}