#requires -Version 5.1
[CmdletBinding()]
param(
    [string]$Repository = 'https://github.com/thanhtpham/dotfiles.git',
    [string]$Destination = (Join-Path $HOME '.dotfiles'),
    [ValidateSet('zed')]
    [string]$Only = 'zed'
)

$ErrorActionPreference = 'Stop'
$git = Get-Command git.exe -CommandType Application
if (-not (Test-Path -LiteralPath $Destination)) {
    & $git.Source clone -- $Repository $Destination
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}
$setup = Join-Path $Destination 'setup.ps1'
if (-not (Test-Path -LiteralPath (Join-Path $Destination '.git')) -or
    -not (Test-Path -LiteralPath $setup -PathType Leaf)) {
    throw "Expected a dotfiles checkout with setup.ps1 at $Destination."
}
& $setup setup -Only $Only
exit $LASTEXITCODE
