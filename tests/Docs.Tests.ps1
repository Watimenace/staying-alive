[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '', Justification = 'Pester shares variables between BeforeAll and It blocks.')]
param()

# Documentation checks: generated images, links, and the GitHub Pages site.

BeforeAll {
    $RepoRoot = Split-Path -Parent $PSScriptRoot
    $Docs = Join-Path $RepoRoot 'docs'
    $Site = 'https://watimenace.github.io/staying-alive/'
    $Pages = @(Get-ChildItem -LiteralPath $Docs -Recurse -File | Where-Object { $_.Extension -eq '.html' })
    $Css = @(Get-ChildItem -LiteralPath $Docs -Recurse -File | Where-Object { $_.Extension -eq '.css' })
    $Readmes = @('README.md', 'README.fr.md' | ForEach-Object { Get-Item -LiteralPath (Join-Path $RepoRoot $_) })

    function Read-Text([string]$Path) { [IO.File]::ReadAllText($Path) -replace "`r`n", "`n" }

    # Local targets of src, href and srcset attributes (and Markdown links), as full paths.
    function Get-LocalTarget {
        param([IO.FileInfo]$File)
        $text = Read-Text $File.FullName
        $refs = @([regex]::Matches($text, '\b(?:src|href|srcset)="([^"]+)"') | ForEach-Object { $_.Groups[1].Value })
        if ($File.Extension -eq '.md') {
            $refs += @([regex]::Matches($text, '\]\(([^)\s]+)\)') | ForEach-Object { $_.Groups[1].Value })
        }
        foreach ($ref in $refs) {
            $path = ($ref -split '[#?]')[0]
            if (-not $path -or $path -match '^(https?:|mailto:|data:)') { continue }
            if ($path.StartsWith('/staying-alive/')) { $full = Join-Path $Docs $path.Substring('/staying-alive/'.Length) }
            else { $full = Join-Path $File.DirectoryName $path }
            if ($path.EndsWith('/')) { $full = Join-Path $full 'index.html' }
            [pscustomobject]@{ File = $File.Name; Ref = $ref; Full = $full }
        }
    }
}

Describe 'Explanatory images' {
    It 'docs/assets/img matches what tools/Build-Diagrams.ps1 writes' {
        $tmp = Join-Path ([IO.Path]::GetTempPath()) ('sa-diagrams-' + [guid]::NewGuid().ToString('N'))
        try {
            & (Join-Path $RepoRoot 'tools/Build-Diagrams.ps1') -OutDir $tmp | Out-Null
            $made = @(Get-ChildItem -LiteralPath $tmp -File)
            $made.Count | Should -Be 16
            foreach ($f in $made) {
                $committed = Join-Path $RepoRoot "docs/assets/img/$($f.Name)"
                Test-Path -LiteralPath $committed | Should -BeTrue -Because $f.Name
                Read-Text $committed | Should -BeExactly (Read-Text $f.FullName) -Because $f.Name
            }
        }
        finally { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
    }

    It 'every SVG is well-formed, has role="img" and a title' {
        foreach ($f in Get-ChildItem -LiteralPath (Join-Path $Docs 'assets/img') -Filter *.svg) {
            $xml = [xml](Read-Text $f.FullName)
            $xml.DocumentElement.GetAttribute('role') | Should -Be 'img' -Because $f.Name
            $xml.DocumentElement['title'] | Should -Not -BeNullOrEmpty -Because $f.Name
        }
    }
}

Describe 'Links' {
    It 'every local file referenced by the READMEs and the site exists' {
        $missing = foreach ($f in @($Readmes) + @($Pages)) {
            Get-LocalTarget -File $f | Where-Object { -not (Test-Path -LiteralPath $_.Full) } |
                ForEach-Object { "$($_.File): $($_.Ref)" }
        }
        $missing | Should -BeNullOrEmpty
    }

    It 'the READMEs show the same images, French ones in their -fr version' {
        $img = { param($p) @([regex]::Matches((Read-Text $p), '(?:src|srcset)="(docs/[^"]+)"') | ForEach-Object { $_.Groups[1].Value }) }
        $en = & $img (Join-Path $RepoRoot 'README.md')
        $fr = & $img (Join-Path $RepoRoot 'README.fr.md')
        $expected = $en | ForEach-Object {
            if ($_ -match '/(tray-states|diagram-[a-z]+)(-dark)?\.svg$') { $_ -replace '(tray-states|diagram-[a-z]+)((-dark)?\.svg)$', '$1-fr$2' } else { $_ }
        }
        $fr | Should -Be $expected
    }

    It 'the READMEs have the same number of sections' {
        $count = { param($p) @((Read-Text $p) -split "`n" | Where-Object { $_ -match '^## ' }).Count }
        & $count (Join-Path $RepoRoot 'README.fr.md') | Should -Be (& $count (Join-Path $RepoRoot 'README.md'))
    }
}

Describe 'GitHub Pages site' {
    It 'has the English page, the French page, a 404 page and .nojekyll' {
        foreach ($p in 'index.html', 'fr/index.html', '404.html', '.nojekyll') {
            Test-Path -LiteralPath (Join-Path $Docs $p) | Should -BeTrue -Because $p
        }
    }

    It 'loads nothing from another host' {
        $hits = foreach ($f in @($Pages) + @($Css)) {
            $text = Read-Text $f.FullName
            [regex]::Matches($text, '\b(?:src|srcset)="https?:[^"]*"|url\(\s*[''"]?https?:[^)]*\)') | ForEach-Object { "$($f.Name): $($_.Value)" }
            foreach ($tag in [regex]::Matches($text, '<link\b[^>]*>')) {
                if ($tag.Value -match 'href="https?:' -and $tag.Value -notmatch 'rel="(canonical|alternate)"') { "$($f.Name): $($tag.Value)" }
            }
        }
        $hits | Should -BeNullOrEmpty
    }

    It '<Page> has a complete head' -ForEach @(
        @{ Page = 'index.html'; Lang = 'en'; Url = '' }
        @{ Page = 'fr/index.html'; Lang = 'fr'; Url = 'fr/' }
    ) {
        $text = Read-Text (Join-Path $Docs $Page)
        $text | Should -Match "<html lang=`"$Lang`""
        $text | Should -Match '<meta name="viewport"'
        $text | Should -Match '<title>[^<]+</title>'
        $text | Should -Match '<meta name="description" content="[^"]{50,}"'
        $text | Should -Match ('<link rel="canonical" href="' + [regex]::Escape($Site + $Url) + '"')
        $text | Should -Match ('<link rel="alternate" hreflang="en" href="' + [regex]::Escape($Site) + '"')
        $text | Should -Match ('<link rel="alternate" hreflang="fr" href="' + [regex]::Escape($Site + 'fr/') + '"')
        $text | Should -Match '<link rel="alternate" hreflang="x-default"'
        $text | Should -Match ('<meta property="og:image" content="' + [regex]::Escape($Site + 'assets/img/og-image.png') + '"')
        $text | Should -Match '<meta property="og:title"'
        $text | Should -Match '<meta name="twitter:card" content="summary_large_image"'
        $text | Should -Match '<link rel="icon"'
        @([regex]::Matches($text, '<h1\b')).Count | Should -Be 1
    }

    It 'the English and French pages have the same sections in the same order' {
        $ids = { param($p) @([regex]::Matches((Read-Text (Join-Path $Docs $p)), '<section\b[^>]*\bid="([^"]+)"') | ForEach-Object { $_.Groups[1].Value }) }
        $en = & $ids 'index.html'
        $en.Count | Should -BeGreaterThan 3
        & $ids 'fr/index.html' | Should -Be $en
    }
}
