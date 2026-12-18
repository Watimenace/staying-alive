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
