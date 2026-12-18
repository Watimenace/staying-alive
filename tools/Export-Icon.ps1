<#
.SYNOPSIS
    Writes assets/StayingAlive.ico: the state 3 tray icon at 16 to 256 px, used by the
    shortcuts and the Installed apps entry.
#>
param(
    [string]$OutFile,   # default: assets/StayingAlive.ico
    [int[]]$Size = @(16, 20, 24, 32, 40, 48, 64, 256),
    [ValidateRange(1, 3)][int]$State = 3
)

$root = Split-Path -Parent $PSScriptRoot
if (-not $OutFile) { $OutFile = Join-Path $root 'assets\StayingAlive.ico' }
. (Join-Path $root 'StayingAlive.ps1')

$bitmaps = @($Size | ForEach-Object { New-StateBitmap -State $State -Size $_ })
try { $bytes = ConvertTo-IcoBytes -Bitmap $bitmaps }
finally { $bitmaps | ForEach-Object { $_.Dispose() } }

$dir = Split-Path -Parent $OutFile
if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
[IO.File]::WriteAllBytes($OutFile, $bytes)
Get-Item -LiteralPath $OutFile
