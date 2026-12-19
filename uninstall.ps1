<#
.SYNOPSIS
    Removes Staying Alive for the current user and puts the power settings back.

.DESCRIPTION
    Stops the running copy, restores the saved power settings (lid action and sleep timeout),
    then removes the shortcuts, the entry in Installed apps, the program folder and the
    state folder (%LOCALAPPDATA%\StayingAlive).

.PARAMETER KeepState
    Keep the state folder (%LOCALAPPDATA%\StayingAlive).
#>
param(
    [string]$InstallDir = (Join-Path $env:LOCALAPPDATA 'Programs\StayingAlive'),
    [string]$StateDir = (Join-Path $env:LOCALAPPDATA 'StayingAlive'),
    [string]$StartupDir = [Environment]::GetFolderPath('Startup'),
    [string]$ProgramsDir = [Environment]::GetFolderPath('Programs'),
    [string]$UninstallKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\StayingAlive',
    [switch]$KeepState
)

function Get-UninstallText {
    if ($PSUICulture -like 'fr*') {
        return @{
            Stopping = 'Fermeture de Staying Alive et remise des réglages d''alimentation'
            Removing = 'Suppression des raccourcis, de l''inscription et des dossiers'
            KeptBad  = 'Les réglages enregistrés n''ont pas pu être remis : {0} est conservé.'
            Done     = 'Staying Alive est désinstallé.'
        }
    }
    @{
        Stopping = 'Closing Staying Alive and putting power settings back'
        Removing = 'Removing shortcuts, app entry and folders'
        KeptBad  = 'The saved settings could not be put back: {0} is kept.'
        Done     = 'Staying Alive is uninstalled.'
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

#endregion

function Uninstall-StayingAlive {
    param(
        [string]$InstallDir,
        [string]$StateDir,
        [string]$StartupDir,
        [string]$ProgramsDir,
        [string]$UninstallKey,
        [switch]$KeepState
    )
    $text = Get-UninstallText

    Write-Step $text.Stopping
    $running = @(Get-StayingAliveProcess)
    if ($running.Count) { Stop-StayingAliveProcess -Process $running }
    $script = Join-Path $InstallDir 'StayingAlive.ps1'
    if (Test-Path -LiteralPath $script) { Invoke-ToolRestore -ScriptPath $script }

    Write-Step $text.Removing
    Set-Location -LiteralPath ([IO.Path]::GetTempPath())   # the program folder may be the current one
    foreach ($link in (Join-Path $StartupDir 'Staying Alive.lnk'), (Join-Path $ProgramsDir 'Staying Alive.lnk')) {
        Remove-Item -LiteralPath $link -Force -ErrorAction SilentlyContinue
    }
    Remove-Item -LiteralPath $UninstallKey -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $InstallDir -Recurse -Force -ErrorAction SilentlyContinue

    # -Restore deletes restore.json once the values are back, or renames it restore.json.bad when
    # it cannot use it: either file left here is the only record of the original settings.
    $pending = @('restore.json', 'restore.json.bad') | ForEach-Object { Join-Path $StateDir $_ } |
        Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    if ($pending) { Write-Warning ($text.KeptBad -f $pending) }
    elseif (-not $KeepState) { Remove-Item -LiteralPath $StateDir -Recurse -Force -ErrorAction SilentlyContinue }

    Write-Host "  $($text.Done)" -ForegroundColor Green
}

if ($MyInvocation.InvocationName -ne '.') {
    Uninstall-StayingAlive -InstallDir $InstallDir -StateDir $StateDir -StartupDir $StartupDir -ProgramsDir $ProgramsDir `
        -UninstallKey $UninstallKey -KeepState:$KeepState
}
