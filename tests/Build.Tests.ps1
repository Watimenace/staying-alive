[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '', Justification = 'Pester shares variables between BeforeAll and It blocks.')]
param()

BeforeAll {
    $Repo = Split-Path -Parent $PSScriptRoot
    $Build = Join-Path $Repo 'tools\Build-Release.ps1'
    $Version = [regex]::Match((Get-Content -LiteralPath (Join-Path $Repo 'StayingAlive.ps1') -Raw), "\`$script:Version = '([^']+)'").Groups[1].Value
    $Out = Join-Path $TestDrive 'dist'
    & $Build -Version $Version -OutDir $Out
    Add-Type -AssemblyName System.IO.Compression.FileSystem
}

Describe 'Build-Release' {
    It 'writes the three release assets' {
        foreach ($name in 'StayingAlive.zip', 'install.ps1', 'SHA256SUMS.txt') {
            Test-Path -LiteralPath (Join-Path $Out $name) | Should -BeTrue
        }
        @(Get-ChildItem -LiteralPath $Out).Count | Should -Be 3
    }

    It 'zip contains exactly StayingAlive.ps1, StayingAlive.ico, install.ps1, install.cmd, uninstall.ps1, uninstall.cmd, README.md, README.fr.md, LICENSE, CHANGELOG.md' {
        $zip = [IO.Compression.ZipFile]::OpenRead((Join-Path $Out 'StayingAlive.zip'))
        try { $names = @($zip.Entries | ForEach-Object { $_.FullName } | Sort-Object) }
        finally { $zip.Dispose() }
        $expected = @('StayingAlive.ps1', 'StayingAlive.ico', 'install.ps1', 'install.cmd', 'uninstall.ps1', 'uninstall.cmd',
            'README.md', 'README.fr.md', 'LICENSE', 'CHANGELOG.md' | Sort-Object)
        $names | Should -Be $expected
    }

    It 'SHA256SUMS.txt lists zip and install.ps1 with lowercase hashes that match' {
        $lines = @(Get-Content -LiteralPath (Join-Path $Out 'SHA256SUMS.txt'))
        $lines.Count | Should -Be 2
        foreach ($name in 'StayingAlive.zip', 'install.ps1') {
            $line = $lines | Where-Object { $_ -like "*  $name" }
            $line | Should -Match '^[0-9a-f]{64}  '
            $hash = (Get-FileHash -LiteralPath (Join-Path $Out $name) -Algorithm SHA256).Hash.ToLowerInvariant()
            $line | Should -Be "$hash  $name"
        }
    }

    It 'stamps the release version into install.ps1 and keeps it pure ASCII without BOM' {
        $bytes = [IO.File]::ReadAllBytes((Join-Path $Out 'install.ps1'))
        $bytes[0] | Should -Not -Be 0xEF
        @($bytes | Where-Object { $_ -gt 127 }).Count | Should -Be 0
        [Text.Encoding]::ASCII.GetString($bytes) | Should -Match ([regex]::Escape("`$script:ReleaseVersion = '$Version'"))
    }

    It 'build fails when -Version differs from $script:Version' {
        { & $Build -Version '0.0.1' -OutDir (Join-Path $TestDrive 'other') } | Should -Throw '*0.0.1*'
    }
}
