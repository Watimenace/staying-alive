<#
.SYNOPSIS
    Builds the release assets in dist/: StayingAlive.zip, install.ps1 and SHA256SUMS.txt.

.DESCRIPTION
    Fails if -Version differs from $script:Version in StayingAlive.ps1 or if CHANGELOG.md has
    no section for it. The install.ps1 asset gets the version stamped in, so that
    "irm .../install.ps1 | iex" downloads the zip of that same release, and is written as
    pure ASCII without BOM.

.EXAMPLE
    ./tools/Build-Release.ps1 -Version 1.0.0
#>
param(
    [Parameter(Mandatory = $true)][string]$Version,
    [string]$OutDir   # default: dist/ at the repository root
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
if (-not $OutDir) { $OutDir = Join-Path $root 'dist' }
$Version = $Version.TrimStart('v')

$scriptVersion = [regex]::Match((Get-Content -LiteralPath (Join-Path $root 'StayingAlive.ps1') -Raw), "\`$script:Version = '([^']+)'").Groups[1].Value
if ($scriptVersion -ne $Version) { throw "Version $Version does not match `$script:Version '$scriptVersion' in StayingAlive.ps1." }
if (-not (Select-String -LiteralPath (Join-Path $root 'CHANGELOG.md') -Pattern ('^## \[' + [regex]::Escape($Version) + '\]') -Quiet)) {
    throw "CHANGELOG.md has no '## [$Version]' section."
}

# install.ps1 with the release version stamped in, pure ASCII, no BOM.
$install = (Get-Content -LiteralPath (Join-Path $root 'install.ps1') -Raw -Encoding UTF8).TrimStart([char]0xFEFF)
$placeholder = "`$script:ReleaseVersion = ''"
if (-not $install.Contains($placeholder)) { throw "install.ps1 has no line $placeholder to stamp." }
$install = $install.Replace($placeholder, "`$script:ReleaseVersion = '$Version'")
if ($install -match '[^\x00-\x7F]') { throw 'install.ps1 must stay pure ASCII.' }

if (Test-Path -LiteralPath $OutDir) { Remove-Item -LiteralPath $OutDir -Recurse -Force }
$stage = Join-Path $OutDir 'package'
New-Item -ItemType Directory -Path $stage -Force | Out-Null

$files = 'StayingAlive.ps1', 'assets\StayingAlive.ico', 'install.cmd', 'uninstall.ps1', 'uninstall.cmd',
'README.md', 'README.fr.md', 'LICENSE', 'CHANGELOG.md'
foreach ($file in $files) { Copy-Item -LiteralPath (Join-Path $root $file) -Destination $stage }
$ascii = New-Object Text.ASCIIEncoding
[IO.File]::WriteAllText((Join-Path $stage 'install.ps1'), $install, $ascii)
[IO.File]::WriteAllText((Join-Path $OutDir 'install.ps1'), $install, $ascii)

Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = Join-Path $OutDir 'StayingAlive.zip'
[IO.Compression.ZipFile]::CreateFromDirectory($stage, $zip, [IO.Compression.CompressionLevel]::Optimal, $false)
Remove-Item -LiteralPath $stage -Recurse -Force

$sums = foreach ($name in 'StayingAlive.zip', 'install.ps1') {
    '{0}  {1}' -f (Get-FileHash -LiteralPath (Join-Path $OutDir $name) -Algorithm SHA256).Hash.ToLowerInvariant(), $name
}
[IO.File]::WriteAllText((Join-Path $OutDir 'SHA256SUMS.txt'), (($sums -join "`n") + "`n"), $ascii)

Get-ChildItem -LiteralPath $OutDir | Select-Object Name, Length
