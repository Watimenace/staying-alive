<#
.SYNOPSIS
    Installs Staying Alive for the current user. No admin rights needed.

.DESCRIPTION
    Next to StayingAlive.ps1 (an extracted release zip or a clone of the repository):
    stops a running copy and puts its power settings back, copies the tool to
    %LOCALAPPDATA%\Programs\StayingAlive, adds Start menu and startup shortcuts, registers
    it in Settings > Apps > Installed apps, and starts it.

    Run on its own (for example with "irm .../install.ps1 | iex"), it first downloads
    StayingAlive.zip from the same GitHub release and checks its SHA256 against the
    release's SHA256SUMS.txt. Nothing is installed if the check fails.

    This file is pure ASCII on purpose: Windows PowerShell 5.1 can decode a downloaded
    script with a legacy code page before running it.

.PARAMETER NoLaunch
    Install without starting the tool.

.PARAMETER Version
    Web install only: the release to download, for example 1.0.0. Default: the release this
    script comes from, or the latest release.

.EXAMPLE
    .\install.cmd
.EXAMPLE
    irm https://github.com/watimenace/staying-alive/releases/latest/download/install.ps1 | iex
#>
param(
    [string]$InstallDir = (Join-Path $env:LOCALAPPDATA 'Programs\StayingAlive'),
    [string]$StartupDir = [Environment]::GetFolderPath('Startup'),
    [string]$ProgramsDir = [Environment]::GetFolderPath('Programs'),
    [string]$UninstallKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\StayingAlive',
    [switch]$NoLaunch,
    [string]$Version
)

$script:Repo = 'watimenace/staying-alive'
$script:ReleaseVersion = ''   # set by tools/Build-Release.ps1 in the copy attached to a release

function Get-InstallText {
    # Accented letters built from their code so that this file stays ASCII.
    $e = [char]0xE9; $eg = [char]0xE8; $oc = [char]0xF4
    if ($PSUICulture -like 'fr*') {
        return @{
            Download = "T${e}l${e}chargement de {0}"
            HashOk   = "Empreinte SHA256 v${e}rifi${e}e."
            HashBad  = "Empreinte SHA256 diff${e}rente : le t${e}l${e}chargement est incomplet ou modifi${e}. Rien n'a ${e}t${e} install${e}."
            NoSums   = "SHA256SUMS.txt ne contient pas StayingAlive.zip. Rien n'a ${e}t${e} install${e}."
            Stopping = "Fermeture de la copie en cours et remise des r${e}glages d'alimentation"
            Copying  = 'Copie des fichiers dans {0}'
            Links    = "Ajout des raccourcis (menu D${e}marrer et d${e}marrage de Windows)"
            Register = "Inscription dans Param${eg}tres > Applications"
            Done     = "Staying Alive est install${e} et lanc${e}. Son ic${oc}ne (un anneau gris) est dans la zone de notification ; cliquez dessus pour l'activer."
            DoneOnly = "Staying Alive est install${e}. Lancez-le depuis le menu D${e}marrer."
        }
    }
    @{
        Download = 'Downloading {0}'
        HashOk   = 'SHA256 checksum verified.'
        HashBad  = 'SHA256 mismatch: the download is incomplete or was altered. Nothing was installed.'
        NoSums   = 'SHA256SUMS.txt has no line for StayingAlive.zip. Nothing was installed.'
        Stopping = 'Closing the running copy and putting power settings back'
        Copying  = 'Copying files to {0}'
        Links    = 'Adding shortcuts (Start menu and Windows startup)'
        Register = 'Registering in Settings > Apps'
        Done     = 'Staying Alive is installed and running. Its icon (a grey ring) is in the notification area; click it to turn it on.'
        DoneOnly = 'Staying Alive is installed. Start it from the Start menu.'
    }
}

function Write-Step { param([string]$Text) Write-Host "  > $Text" -ForegroundColor Cyan }

#region Windows calls (thin wrappers, replaced by mocks in the tests)

function Get-StayingAliveProcess {
    Get-CimInstance Win32_Process -Filter "Name = 'powershell.exe' OR Name = 'pwsh.exe'" |
        Where-Object { $_.CommandLine -match 'StayingAlive\.ps1' -and $_.CommandLine -notmatch '-Restore' -and $_.ProcessId -ne $PID }
}

function Stop-StayingAliveProcess {
    param([object[]]$Process)
    foreach ($p in $Process) { Stop-Process -Id $p.ProcessId -Force -ErrorAction SilentlyContinue }
    foreach ($p in $Process) { Wait-Process -Id $p.ProcessId -Timeout 10 -ErrorAction SilentlyContinue }
}

function Invoke-ToolRestore {
    param([string]$ScriptPath)
    $ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    & $ps -NoProfile -ExecutionPolicy Bypass -File $ScriptPath -Restore
}

function Get-WebFile {
    param([string]$Uri, [string]$OutFile)
    $ProgressPreference = 'SilentlyContinue'   # the progress bar makes downloads very slow on 5.1
    Invoke-WebRequest -Uri $Uri -OutFile $OutFile -UseBasicParsing
}

function New-Shortcut {
    param([string]$Path, [string]$Target, [string]$Arguments, [string]$Icon, [string]$WorkingDirectory)
    $dir = Split-Path -Parent $Path
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $shell = New-Object -ComObject WScript.Shell
    $link = $shell.CreateShortcut($Path)
    $link.TargetPath = $Target
    $link.Arguments = $Arguments
    $link.IconLocation = "$Icon,0"
    $link.WorkingDirectory = $WorkingDirectory
    $link.Description = 'Keeps your PC awake, even with the lid closed.'
    $link.Save()
}

function Start-Tool {
    param([string]$Target, [string]$Arguments)
    Start-Process -FilePath $Target -ArgumentList $Arguments
}

#endregion

function Get-ToolVersion {
    param([string]$ScriptPath)
    $m = [regex]::Match((Get-Content -LiteralPath $ScriptPath -Raw), "\`$script:Version = '([^']+)'")
    if ($m.Success) { $m.Groups[1].Value } else { '0.0.0' }
}

function Test-ReleaseZip {
    param([string]$ZipPath, [string]$SumsPath, [hashtable]$Text)
    $line = Get-Content -LiteralPath $SumsPath | Where-Object { $_ -match '^\s*[0-9a-fA-F]{64}\s+\*?StayingAlive\.zip\s*$' } | Select-Object -First 1
    if (-not $line) { throw $Text.NoSums }
    $expected = [regex]::Match($line, '[0-9a-fA-F]{64}').Value.ToLowerInvariant()
    $actual = (Get-FileHash -LiteralPath $ZipPath -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actual -ne $expected) { throw $Text.HashBad }
}

# Downloads and checks the release zip into $Destination, expands it to $Destination\package.
function Get-ReleasePackage {
    param([string]$Version, [string]$Destination, [hashtable]$Text)
    if (-not $Version) { $Version = $script:ReleaseVersion }
    $base = if ($Version) { "https://github.com/$script:Repo/releases/download/v$($Version.TrimStart('v'))" }
    else { "https://github.com/$script:Repo/releases/latest/download" }

    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    New-Item -ItemType Directory -Path $Destination -Force | Out-Null
    $zip = Join-Path $Destination 'StayingAlive.zip'
    $sums = Join-Path $Destination 'SHA256SUMS.txt'
    Write-Step ($Text.Download -f "$base/StayingAlive.zip")
    Get-WebFile -Uri "$base/StayingAlive.zip" -OutFile $zip
    Get-WebFile -Uri "$base/SHA256SUMS.txt" -OutFile $sums
    Test-ReleaseZip -ZipPath $zip -SumsPath $sums -Text $Text
    Write-Step $Text.HashOk
    Expand-Archive -LiteralPath $zip -DestinationPath (Join-Path $Destination 'package') -Force
}

function Set-UninstallEntry {
    param([string]$Key, [string]$InstallDir, [string]$Version)
    $ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $sizeKb = [int]((Get-ChildItem -LiteralPath $InstallDir -File | Measure-Object -Property Length -Sum).Sum / 1KB)
    if (-not (Test-Path -LiteralPath $Key)) { New-Item -Path $Key -Force | Out-Null }
    $values = [ordered]@{
        DisplayName     = 'Staying Alive'
        DisplayVersion  = $Version
        Publisher       = 'Watimenace'
        URLInfoAbout    = "https://github.com/$script:Repo"
        DisplayIcon     = Join-Path $InstallDir 'StayingAlive.ico'
        InstallLocation = $InstallDir
        InstallDate     = (Get-Date).ToString('yyyyMMdd')
        UninstallString = '"{0}" -NoProfile -ExecutionPolicy Bypass -File "{1}"' -f $ps, (Join-Path $InstallDir 'uninstall.ps1')
    }
    foreach ($name in $values.Keys) { Set-ItemProperty -LiteralPath $Key -Name $name -Value $values[$name] -Type String }
    foreach ($name in 'NoModify', 'NoRepair') { Set-ItemProperty -LiteralPath $Key -Name $name -Value 1 -Type DWord }
    Set-ItemProperty -LiteralPath $Key -Name 'EstimatedSize' -Value $sizeKb -Type DWord
}

function Install-StayingAlive {
    param(
        [string]$SourceDir,
        [string]$InstallDir,
        [string]$StartupDir,
        [string]$ProgramsDir,
        [string]$UninstallKey,
        [switch]$NoLaunch,
        [string]$Version,
        [string]$TempRoot = [IO.Path]::GetTempPath()
    )
    $ErrorActionPreference = 'Stop'
    $text = Get-InstallText
    $temp = $null
    try {
        if (-not $SourceDir) {
            $temp = Join-Path $TempRoot ('StayingAlive-' + [guid]::NewGuid().ToString('N'))
            Get-ReleasePackage -Version $Version -Destination $temp -Text $text
            $SourceDir = Join-Path $temp 'package'
        }
        $script = Join-Path $SourceDir 'StayingAlive.ps1'
        $icon = @((Join-Path $SourceDir 'StayingAlive.ico'), (Join-Path $SourceDir 'assets\StayingAlive.ico')) |
            Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
        $files = @($script, $icon, (Join-Path $SourceDir 'uninstall.ps1'))

        # A running copy holds the power settings it changed: stop it and put them back first.
        $running = @(Get-StayingAliveProcess)
        if ($running.Count) {
            Write-Step $text.Stopping
            Stop-StayingAliveProcess -Process $running
        }
        $installed = Join-Path $InstallDir 'StayingAlive.ps1'
        Invoke-ToolRestore -ScriptPath $(if (Test-Path -LiteralPath $installed) { $installed } else { $script })

        Write-Step ($text.Copying -f $InstallDir)
        New-Item -ItemType Directory -Path $InstallDir -Force | Out-Null
        foreach ($file in $files) {
            Copy-Item -LiteralPath $file -Destination $InstallDir -Force
            Unblock-File -LiteralPath (Join-Path $InstallDir (Split-Path -Leaf $file))
        }

        Write-Step $text.Links
        $conhost = Join-Path $env:SystemRoot 'System32\conhost.exe'
        # conhost --headless runs PowerShell without flashing a console window.
        $arguments = '--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "{0}"' -f $installed
        foreach ($dir in $StartupDir, $ProgramsDir) {
            New-Shortcut -Path (Join-Path $dir 'Staying Alive.lnk') -Target $conhost -Arguments $arguments `
                -Icon (Join-Path $InstallDir 'StayingAlive.ico') -WorkingDirectory $InstallDir
        }

        Write-Step $text.Register
        Set-UninstallEntry -Key $UninstallKey -InstallDir $InstallDir -Version (Get-ToolVersion -ScriptPath $installed)

        if ($NoLaunch) { Write-Host "  $($text.DoneOnly)" -ForegroundColor Green }
        else {
            Start-Tool -Target $conhost -Arguments $arguments
            Write-Host "  $($text.Done)" -ForegroundColor Green
        }
    }
    finally {
        if ($temp) { Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue }
    }
}

# Run unless dot-sourced (tests). Next to StayingAlive.ps1 = local install, otherwise web install.
if ($MyInvocation.InvocationName -ne '.') {
    $source = if ($PSScriptRoot -and (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'StayingAlive.ps1'))) { $PSScriptRoot } else { '' }
    Install-StayingAlive -SourceDir $source -InstallDir $InstallDir -StartupDir $StartupDir -ProgramsDir $ProgramsDir `
        -UninstallKey $UninstallKey -NoLaunch:$NoLaunch -Version $Version
}
