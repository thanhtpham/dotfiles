#requires -Version 5.1
[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [ValidateSet('setup', 'list', 'link', 'unlink', 'adopt', 'collect', 'status', 'pull', 'push', 'sync')]
    [string]$Action = 'setup',

    [ValidateSet('zed')]
    [string]$Only = 'zed',

    [string[]]$Files
)

$ErrorActionPreference = 'Stop'
$Action = $Action.ToLowerInvariant()
if ($Action -eq 'list') {
    Write-Output 'zed - Zed user configuration'
    return
}
if ($Action -eq 'setup') {
    switch ($Only) {
        'zed' { $Action = 'link' }
    }
}
if ($Action -ne 'adopt' -and $Files.Count -gt 0) {
    throw '-Files is used with adopt.'
}

# Use the Bash included with native Git for Windows, even when WSL is on PATH.
$git = Get-Command git.exe -CommandType Application
$gitExecPath = & $git.Source --exec-path
if ($LASTEXITCODE -ne 0) { throw 'Could not locate Git for Windows.' }
$gitBash = [IO.Path]::GetFullPath((Join-Path $gitExecPath '../../../bin/bash.exe'))
if (-not (Test-Path -LiteralPath $gitBash -PathType Leaf)) {
    throw 'Git for Windows with its bundled Bash is required.'
}
& $gitBash (Join-Path $PSScriptRoot 'scripts/config.sh') $Action @Files
exit $LASTEXITCODE
