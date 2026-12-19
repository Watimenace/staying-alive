[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '', Justification = 'Pester shares variables between BeforeAll, BeforeEach and It blocks.')]
param()

BeforeAll {
    $Repo = Split-Path -Parent $PSScriptRoot

    # A source folder laid out like the release zip.
    function New-TestPackage {
        param([string]$Path)
        New-Item -ItemType Directory -Path $Path -Force | Out-Null
        foreach ($name in 'StayingAlive.ps1', 'install.ps1', 'uninstall.ps1') {
            Copy-Item -LiteralPath (Join-Path $Repo $name) -Destination $Path
        }
        [IO.File]::WriteAllBytes((Join-Path $Path 'StayingAlive.ico'), [byte[]](0, 0, 1, 0))
    }

    function New-TestLayout {
        $root = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
        @{
            Source  = Join-Path $root 'src'
            Options = @{
                InstallDir   = Join-Path $root 'Programs\StayingAlive'
                StartupDir   = Join-Path $root 'Startup'
                ProgramsDir  = Join-Path $root 'StartMenu'
                UninstallKey = 'TestRegistry:\Uninstall\StayingAlive'
            }
            State   = Join-Path $root 'State'
            Temp    = Join-Path $root 'Temp'
        }
    }
}

Describe 'install.ps1' {
    BeforeAll {
        . (Join-Path $Repo 'install.ps1')
    }

    BeforeEach {
        $t = New-TestLayout
        $o = $t.Options
        New-TestPackage -Path $t.Source
        Remove-Item -LiteralPath 'TestRegistry:\Uninstall' -Recurse -Force -ErrorAction SilentlyContinue
        Mock Get-StayingAliveProcess { @() }
        Mock Stop-StayingAliveProcess { }
        Mock Invoke-ToolRestore { }
        Mock Start-Tool { }
        Mock Unblock-File { }
        Mock Write-Host { }
    }

    It 'is pure ASCII so that "irm | iex" cannot garble it' {
        $bytes = [IO.File]::ReadAllBytes((Join-Path $Repo 'install.ps1'))
        @($bytes | Select-Object -Skip 3 | Where-Object { $_ -gt 127 }).Count | Should -Be 0
    }

    It 'local install copies script, icon, uninstaller and unblocks them' {
        Install-StayingAlive -SourceDir $t.Source @o -NoLaunch

        foreach ($name in 'StayingAlive.ps1', 'StayingAlive.ico', 'uninstall.ps1') {
            Test-Path -LiteralPath (Join-Path $t.Options.InstallDir $name) | Should -BeTrue
            Should -Invoke Unblock-File -Times 1 -Exactly -ParameterFilter { $LiteralPath -like "*\$name" }
        }
        Should -Invoke Start-Tool -Times 0 -Exactly
    }

    It 'creates Startup and Start-menu shortcuts targeting conhost --headless powershell ... -File <installDir>\StayingAlive.ps1' {
        Install-StayingAlive -SourceDir $t.Source @o -NoLaunch

        $shell = New-Object -ComObject WScript.Shell
        foreach ($dir in $t.Options.StartupDir, $t.Options.ProgramsDir) {
            $lnk = $shell.CreateShortcut((Join-Path $dir 'Staying Alive.lnk'))
            $lnk.TargetPath | Should -BeLike '*\System32\conhost.exe'
            $lnk.Arguments | Should -Be ('--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "{0}"' -f (Join-Path $t.Options.InstallDir 'StayingAlive.ps1'))
            $lnk.IconLocation | Should -BeLike '*StayingAlive.ico,0'
            $lnk.WorkingDirectory | Should -Be $t.Options.InstallDir
        }
    }

    It 'registers an HKCU uninstall entry with DisplayName, DisplayVersion, Publisher Watimenace, UninstallString, DisplayIcon, InstallLocation, NoModify, NoRepair' {
        Install-StayingAlive -SourceDir $t.Source @o -NoLaunch

        $entry = Get-ItemProperty -LiteralPath $t.Options.UninstallKey
        $entry.DisplayName | Should -Be 'Staying Alive'
        $entry.DisplayVersion | Should -Match '^\d+\.\d+\.\d+$'
        $entry.Publisher | Should -Be 'Watimenace'
        $entry.UninstallString | Should -BeLike ('*powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "{0}"' -f (Join-Path $t.Options.InstallDir 'uninstall.ps1'))
        $entry.DisplayIcon | Should -Be (Join-Path $t.Options.InstallDir 'StayingAlive.ico')
        $entry.InstallLocation | Should -Be $t.Options.InstallDir
        $entry.NoModify | Should -Be 1
        $entry.NoRepair | Should -Be 1
        $entry.URLInfoAbout | Should -Be 'https://github.com/watimenace/staying-alive'
    }

    It 'starts the tool unless -NoLaunch is given' {
        Install-StayingAlive -SourceDir $t.Source @o
        Should -Invoke Start-Tool -Times 1 -Exactly
    }

    It 'stops a running instance and restores settings before replacing files' {
        New-Item -ItemType Directory -Path $t.Options.InstallDir -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $t.Options.InstallDir 'StayingAlive.ps1') -Value '# old copy'
        Mock Get-StayingAliveProcess { [pscustomobject]@{ ProcessId = 4242 } }
        Mock Invoke-ToolRestore { $script:ScriptAtRestore = Get-Content -LiteralPath $ScriptPath -Raw }

        Install-StayingAlive -SourceDir $t.Source @o -NoLaunch

        Should -Invoke Stop-StayingAliveProcess -Times 1 -Exactly -ParameterFilter { $Process.ProcessId -eq 4242 }
        Should -Invoke Invoke-ToolRestore -Times 1 -Exactly
        $script:ScriptAtRestore | Should -Match '# old copy'
        Get-Content -LiteralPath (Join-Path $t.Options.InstallDir 'StayingAlive.ps1') -Raw | Should -Not -Match '# old copy'
    }

    It 'web install refuses a zip whose SHA256 does not match SHA256SUMS.txt' {
        Mock Get-WebFile {
            if ($Uri -like '*/SHA256SUMS.txt') { Set-Content -LiteralPath $OutFile -Value ('{0}  StayingAlive.zip' -f ('0' * 64)) }
            else { [IO.File]::WriteAllBytes($OutFile, [byte[]](80, 75, 5, 6)) }
        }

        { Install-StayingAlive @o -NoLaunch -TempRoot $t.Temp } | Should -Throw '*SHA256*'

        Test-Path -LiteralPath $t.Options.InstallDir | Should -BeFalse
        @(Get-ChildItem -LiteralPath $t.Temp -ErrorAction SilentlyContinue).Count | Should -Be 0
    }

    It 'web install downloads <Expected> for version "<Version>"' -ForEach @(
        @{ Version = ''; Expected = 'https://github.com/watimenace/staying-alive/releases/latest/download/StayingAlive.zip' }
        @{ Version = '1.2.3'; Expected = 'https://github.com/watimenace/staying-alive/releases/download/v1.2.3/StayingAlive.zip' }
    ) {
        $zipSource = $t.Source
        Mock Get-WebFile {
            if ($Uri -like '*/SHA256SUMS.txt') {
                $zip = Join-Path (Split-Path $OutFile) 'StayingAlive.zip'
                Set-Content -LiteralPath $OutFile -Value ('{0}  StayingAlive.zip' -f (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLowerInvariant())
            }
            else {
                Add-Type -AssemblyName System.IO.Compression.FileSystem
                [IO.Compression.ZipFile]::CreateFromDirectory($zipSource, $OutFile)
            }
        }

        Install-StayingAlive @o -NoLaunch -TempRoot $t.Temp -Version $Version

        Should -Invoke Get-WebFile -Times 1 -Exactly -ParameterFilter { $Uri -eq $Expected }
        Test-Path -LiteralPath (Join-Path $t.Options.InstallDir 'StayingAlive.ps1') | Should -BeTrue
        @(Get-ChildItem -LiteralPath $t.Temp -ErrorAction SilentlyContinue).Count | Should -Be 0
    }
}

Describe 'uninstall.ps1' {
    BeforeAll {
        . (Join-Path $Repo 'uninstall.ps1')
    }

    BeforeEach {
        $t = New-TestLayout
        $o = $t.Options
        New-TestPackage -Path $o.InstallDir
        New-Item -ItemType Directory -Path $o.StartupDir, $o.ProgramsDir, $t.State -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $o.StartupDir 'Staying Alive.lnk') -Value 'x'
        Set-Content -LiteralPath (Join-Path $o.ProgramsDir 'Staying Alive.lnk') -Value 'x'
        New-Item -Path $o.UninstallKey -Force | Out-Null
        Mock Get-StayingAliveProcess { [pscustomobject]@{ ProcessId = 4242 } }
        Mock Stop-StayingAliveProcess { }
        Mock Invoke-ToolRestore { }
        Mock Write-Host { }
    }

    It 'uninstall restores settings, removes shortcuts, uninstall entry, install and state folders' {
        Uninstall-StayingAlive @o -StateDir $t.State

        Should -Invoke Stop-StayingAliveProcess -Times 1 -Exactly
        Should -Invoke Invoke-ToolRestore -Times 1 -Exactly -ParameterFilter { $ScriptPath -eq (Join-Path $o.InstallDir 'StayingAlive.ps1') }
        Test-Path -LiteralPath (Join-Path $o.StartupDir 'Staying Alive.lnk') | Should -BeFalse
        Test-Path -LiteralPath (Join-Path $o.ProgramsDir 'Staying Alive.lnk') | Should -BeFalse
        Test-Path -LiteralPath $o.UninstallKey | Should -BeFalse
        Test-Path -LiteralPath $o.InstallDir | Should -BeFalse
        Test-Path -LiteralPath $t.State | Should -BeFalse
    }

    It 'keeps the state folder with -KeepState' {
        Uninstall-StayingAlive @o -StateDir $t.State -KeepState
        Test-Path -LiteralPath $t.State | Should -BeTrue
    }

    It 'keeps the state folder when settings could not be put back' {
        Set-Content -LiteralPath (Join-Path $t.State 'restore.json') -Value '{}'
        Uninstall-StayingAlive @o -StateDir $t.State
        Test-Path -LiteralPath (Join-Path $t.State 'restore.json') | Should -BeTrue
    }

    It 'keeps the state folder and warns when the restore set restore.json.bad aside' {
        # -Restore never leaves restore.json behind: on failure it renames it restore.json.bad,
        # which then holds the only copy of the original values.
        Set-Content -LiteralPath (Join-Path $t.State 'restore.json.bad') -Value '{}'
        Mock Write-Warning { }

        Uninstall-StayingAlive @o -StateDir $t.State

        Test-Path -LiteralPath (Join-Path $t.State 'restore.json.bad') | Should -BeTrue
        Should -Invoke Write-Warning -Times 1 -Exactly -ParameterFilter { $Message -like '*restore.json.bad*' }
    }
}
