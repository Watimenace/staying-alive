# Repository-wide checks. Every change must keep them green.

BeforeAll {
    $RepoRoot = Split-Path -Parent $PSScriptRoot
    $Tracked = @(git -C $RepoRoot ls-files)
    $Binary = '\.(png|ico|gif|jpg|jpeg|woff2|zip)$'
    $TrackedText = @($Tracked | Where-Object { $_ -notmatch $Binary })

    function Get-TrackedMatch {
        param([string]$Pattern)
        foreach ($rel in $TrackedText) {
            $full = Join-Path $RepoRoot $rel
            if (-not (Test-Path -LiteralPath $full)) { continue }
            $text = [IO.File]::ReadAllText($full)
            foreach ($m in [regex]::Matches($text, $Pattern)) {
                [pscustomobject]@{ File = $rel; Value = $m.Value }
            }
        }
    }
}

Describe 'Repository hygiene' {
    It 'every PowerShell file starts with a UTF-8 BOM' {
        $bad = Get-ChildItem -LiteralPath $RepoRoot -Recurse -File |
            Where-Object { $_.Extension -in '.ps1', '.psm1', '.psd1' } |
            Where-Object { $_.FullName -notmatch '[\\/](\.git|dist|\.superpowers)[\\/]' } |
            Where-Object {
                $b = [IO.File]::ReadAllBytes($_.FullName)
                -not ($b.Length -ge 3 -and $b[0] -eq 0xEF -and $b[1] -eq 0xBB -and $b[2] -eq 0xBF)
            } |
            ForEach-Object { $_.Name }
        $bad | Should -BeNullOrEmpty
    }

    It 'no other tracked file starts with a byte order mark' {
        $bad = $Tracked | Where-Object { $_ -notmatch '\.(ps1|psm1|psd1)$' } | Where-Object {
            $full = Join-Path $RepoRoot $_
            if (-not (Test-Path -LiteralPath $full)) { return $false }
            $b = [IO.File]::ReadAllBytes($full)
            $b.Length -ge 3 -and $b[0] -eq 0xEF -and $b[1] -eq 0xBB -and $b[2] -eq 0xBF
        }
        $bad | Should -BeNullOrEmpty
    }

    It 'the application icon is a well-formed .ico file' {
        $b = [IO.File]::ReadAllBytes((Join-Path $RepoRoot 'assets/StayingAlive.ico'))
        [BitConverter]::ToUInt16($b, 0) | Should -Be 0   # reserved
        [BitConverter]::ToUInt16($b, 2) | Should -Be 1   # type: icon
        $count = [BitConverter]::ToUInt16($b, 4)
        $count | Should -BeGreaterThan 0
        for ($i = 0; $i -lt $count; $i++) {
            $entry = 6 + 16 * $i
            $size = [BitConverter]::ToUInt32($b, $entry + 8)
            $offset = [BitConverter]::ToUInt32($b, $entry + 12)
            ($offset + $size) | Should -BeLessOrEqual $b.Length
            # every image is a PNG (89 50 4E 47) or starts with a 40-byte BITMAPINFOHEADER
            [BitConverter]::ToUInt32($b, $offset) | Should -BeIn @(0x474E5089, 40)
        }
    }

    It 'no tracked file contains an absolute user path' {
        $hits = Get-TrackedMatch -Pattern '[A-Za-z]:[\\/]+Users[\\/]+'
        $hits | Should -BeNullOrEmpty
    }

    It 'no tracked file contains an e-mail address except noreply and example.com' {
        $hits = Get-TrackedMatch -Pattern '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}' |
            Where-Object { $_.Value -notmatch 'noreply' -and $_.Value -notmatch '@example\.(com|org)$' }
        $hits | Should -BeNullOrEmpty
    }

    It 'no assistant or design files are tracked' {
        $Tracked | Where-Object { $_ -match '(^|/)(CLAUDE\.md|\.claude/|conception/|\.superpowers/)' } |
            Should -BeNullOrEmpty
    }
}
