<#
.SYNOPSIS
    Renders the site's raster images with Microsoft Edge in headless mode.

.DESCRIPTION
    - docs/assets/img/og-image.png        1200 x 630  (Open Graph / Twitter card)
    - docs/assets/img/social-preview.png  1280 x 640  (GitHub social preview, uploaded by hand)
    - docs/assets/img/apple-touch-icon.png 180 x 180
    - docs/favicon.ico                    16, 32 and 48 px
    The cards come from tools/og/og.html, the icons from docs/assets/img/icon.svg.
#>
param([string]$Edge)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
if (-not $Edge) {
    $Edge = @((Join-Path ${env:ProgramFiles(x86)} 'Microsoft\Edge\Application\msedge.exe'),
        (Join-Path $env:ProgramFiles 'Microsoft\Edge\Application\msedge.exe')) |
        Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
}
if (-not $Edge) { throw 'Microsoft Edge not found. Pass -Edge <path to msedge.exe>.' }

$img = Join-Path $root 'docs\assets\img'
$work = Join-Path ([IO.Path]::GetTempPath()) ('staying-alive-render-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $work -Force | Out-Null

function Invoke-Render {
    param([string]$Url, [string]$OutFile, [int]$Width, [int]$Height, [switch]$Transparent)
    # --allow-file-access-from-files lets the card load the self-hosted font from a file: URL.
    $arguments = @('--headless=new', '--disable-gpu', '--hide-scrollbars', '--no-first-run', '--force-device-scale-factor=1', '--allow-file-access-from-files',
        "--user-data-dir=`"$(Join-Path $work 'profile')`"", "--window-size=$Width,$Height", "--screenshot=`"$OutFile`"")
    if ($Transparent) { $arguments += '--default-background-color=00000000' }
    $arguments += "`"$Url`""
    Remove-Item -LiteralPath $OutFile -ErrorAction SilentlyContinue
    $edgeProcess = Start-Process -FilePath $Edge -ArgumentList $arguments -WindowStyle Hidden -PassThru
    # Headless Edge sometimes writes the screenshot and then never exits: wait for the file, not the process.
    $deadline = (Get-Date).AddSeconds(60)
    while (-not $edgeProcess.HasExited -and -not (Test-Path -LiteralPath $OutFile) -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 250 }
    if (-not $edgeProcess.WaitForExit(5000)) {
        Get-CimInstance Win32_Process -Filter "Name='msedge.exe'" |
            Where-Object { $_.CommandLine -like "*$work*" } |
            ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
    }
    if (-not (Test-Path -LiteralPath $OutFile)) { throw "Edge did not write $OutFile" }
}

function New-IconPage {
    param([int]$Size, [string]$Background = 'transparent')
    $page = Join-Path $work "icon-$Size.html"
    $svg = ([Uri](Join-Path $img 'icon.svg')).AbsoluteUri
    $html = "<!doctype html><html><body style=`"margin:0;background:$Background`"><img src=`"$svg`" width=`"$Size`" height=`"$Size`" style=`"display:block`" alt=`"`"></body></html>"
    [IO.File]::WriteAllText($page, $html)
    ([Uri]$page).AbsoluteUri
}

try {
    $og = ([Uri](Join-Path $root 'tools\og\og.html')).AbsoluteUri
    Invoke-Render -Url $og -OutFile (Join-Path $img 'og-image.png') -Width 1200 -Height 630
    Invoke-Render -Url $og -OutFile (Join-Path $img 'social-preview.png') -Width 1280 -Height 640
    # iOS rounds the corners itself: the touch icon is a full-bleed green square.
    Invoke-Render -Url (New-IconPage -Size 180 -Background '#6BB700') -OutFile (Join-Path $img 'apple-touch-icon.png') -Width 180 -Height 180

    # favicon.ico: each size rendered on its own for crisp edges, then packed.
    . (Join-Path $root 'StayingAlive.ps1')
    $bitmaps = foreach ($size in 16, 32, 48) {
        $png = Join-Path $work "favicon-$size.png"
        Invoke-Render -Url (New-IconPage -Size $size) -OutFile $png -Width $size -Height $size -Transparent
        $file = [System.Drawing.Image]::FromFile($png)
        try { New-Object System.Drawing.Bitmap $file } finally { $file.Dispose() }
    }
    try { [IO.File]::WriteAllBytes((Join-Path $root 'docs\favicon.ico'), (ConvertTo-IcoBytes -Bitmap $bitmaps)) }
    finally { $bitmaps | ForEach-Object { $_.Dispose() } }
}
finally {
    Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}

foreach ($name in 'og-image.png', 'social-preview.png', 'apple-touch-icon.png') {
    $path = Join-Path $img $name
    $i = [System.Drawing.Image]::FromFile($path)
    try { '{0,-22} {1} x {2}  {3:N0} KB' -f $name, $i.Width, $i.Height, ((Get-Item -LiteralPath $path).Length / 1KB) } finally { $i.Dispose() }
}
'{0,-22} {1:N0} bytes' -f 'favicon.ico', (Get-Item -LiteralPath (Join-Path $root 'docs\favicon.ico')).Length
