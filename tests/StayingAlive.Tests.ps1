[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '', Justification = 'Pester shares variables between BeforeAll, BeforeEach and It blocks.')]
param()

BeforeAll {
    . (Join-Path $PSScriptRoot '..\StayingAlive.ps1')

    $Balanced = [guid]'381b4222-f694-41f0-9685-ff5bb260df2e'
    $Other = [guid]'8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'
    $Lid = [guid]'5ca83367-6e45-459f-a27b-476b1d01c936'
    $Standby = [guid]'29f6c1db-86da-48c5-9fdb-f2b67b1f44da'

    function ConvertTo-SnapshotJson {
        param([guid]$Scheme, [int]$LidAC = 1, [int]$LidDC = 1, [int]$StandbyAC = 1800, [int]$StandbyDC = 900)
        '{{"version":1,"scheme":"{0}","lid":{{"ac":{1},"dc":{2}}},"standby":{{"ac":{3},"dc":{4}}},"savedAt":"2026-12-18T10:00:00Z"}}' -f
            $Scheme, $LidAC, $LidDC, $StandbyAC, $StandbyDC
    }
}

Describe 'App state' {
    BeforeEach {
        $script:Balloons = New-Object System.Collections.Generic.List[object]
        $tray = [pscustomobject]@{ Visible = $false; Icon = $null; Text = '' }
        # ShowBalloonTip(timeout, title, text, icon): record the text and whether the icon was visible.
        $tray | Add-Member -MemberType ScriptMethod -Name ShowBalloonTip -Value {
            $script:Balloons.Add([pscustomobject]@{ Text = $args[2]; TrayVisible = $this.Visible })
        }
        $items = @{}
        foreach ($i in 1..3) { $items[$i] = [pscustomobject]@{ Checked = $false } }
        $script:App = @{
            Ui = Get-UiStrings -Culture 'en-US'; Policy = $false; Current = 1; BagShown = $true
            Icons = @{ 1 = 'icon-1'; 2 = 'icon-2'; 3 = 'icon-3' }; Tray = $tray
            Timer = [pscustomobject]@{ Enabled = $false }; Items = $items
        }
        Mock Send-ZeroMouseMove { }
        Mock Enable-SystemRequired { }
        Mock Disable-SystemRequired { }
        Mock Enable-LidOverride { }
        Mock Get-BatteryStatus { [pscustomobject]@{ OnBattery = $false; Percent = 100 } }
    }

    It 'shows the tray icon before the startup restore, so its warning is not lost' {
        Mock Restore-PowerSettings { $script:RestoreFailed = $true; $false }

        Start-AppTray

        $script:Balloons.Count | Should -Be 1
        $script:Balloons[0].Text | Should -Be $script:App.Ui.RestoreBad
        $script:Balloons[0].TrayVisible | Should -BeTrue
        $script:App.Tray.Icon | Should -Be 'icon-1'
    }

    It 'choosing state 3 again while in state 3 changes nothing' {
        $script:App.Current = 3
        Mock Restore-PowerSettings { $false }

        Set-AppState -State 3

        Should -Invoke Enable-LidOverride -Times 0
        Should -Invoke Restore-PowerSettings -Times 0
        $script:App.Current | Should -Be 3
    }
}

Describe 'Get-NextState' {
    It 'goes from <Current> to <Next> when the lid mode is available' -ForEach @(
        @{ Current = 1; Next = 2 }
        @{ Current = 2; Next = 3 }
        @{ Current = 3; Next = 1 }
    ) {
        Get-NextState -Current $Current -LidAvailable $true | Should -Be $Next
    }

    It 'goes from <Current> to <Next> when the lid mode is not available' -ForEach @(
        @{ Current = 1; Next = 2 }
        @{ Current = 2; Next = 1 }
    ) {
        Get-NextState -Current $Current -LidAvailable $false | Should -Be $Next
    }
}

Describe 'Resolve-TargetState' {
    It 'returns <Expected> for state <Requested>, policy <Policy>, on battery <OnBattery> at <Percent> %' -ForEach @(
        @{ Requested = 3; Policy = $true; OnBattery = $false; Percent = 100; Expected = 2 }
        @{ Requested = 3; Policy = $false; OnBattery = $true; Percent = 10; Expected = 2 }
        @{ Requested = 3; Policy = $false; OnBattery = $true; Percent = 11; Expected = 3 }
        @{ Requested = 3; Policy = $false; OnBattery = $false; Percent = 5; Expected = 3 }
        @{ Requested = 3; Policy = $false; OnBattery = $true; Percent = $null; Expected = 3 }
        @{ Requested = 1; Policy = $true; OnBattery = $true; Percent = 5; Expected = 1 }
        @{ Requested = 2; Policy = $true; OnBattery = $true; Percent = 5; Expected = 2 }
    ) {
        $battery = [pscustomobject]@{ OnBattery = $OnBattery; Percent = $Percent }
        Resolve-TargetState -Requested $Requested -PolicyManaged $Policy -Battery $battery | Should -Be $Expected
    }
}

Describe 'Power snapshot and restore' {
    BeforeEach {
        $file = Join-Path $TestDrive 'state\restore.json'
        Remove-Item -LiteralPath (Join-Path $TestDrive 'state') -Recurse -Force -ErrorAction SilentlyContinue

        Mock Get-ActiveSchemeGuid { [guid]'381b4222-f694-41f0-9685-ff5bb260df2e' }
        Mock Get-PowerValue {
            if ($Setting -eq [guid]'5ca83367-6e45-459f-a27b-476b1d01c936') { [pscustomobject]@{ AC = 1; DC = 1 } }
            else { [pscustomobject]@{ AC = 1800; DC = 900 } }
        }
        Mock Set-PowerValue { }
        Mock Set-ActiveScheme { }
    }

    It 'snapshot records scheme, lid and standby values' {
        Save-PowerSnapshot -File $file

        $saved = Get-Content -LiteralPath $file -Raw | ConvertFrom-Json
        $saved.version | Should -Be 1
        $saved.scheme | Should -Be $Balanced.ToString()
        $saved.lid.ac | Should -Be 1
        $saved.lid.dc | Should -Be 1
        $saved.standby.ac | Should -Be 1800
        $saved.standby.dc | Should -Be 900
        $saved.savedAt | Should -Not -BeNullOrEmpty
    }

    It 'snapshot never overwrites an existing file' {
        New-Item -ItemType Directory -Path (Split-Path $file) -Force | Out-Null
        $original = ConvertTo-SnapshotJson -Scheme $Other -LidAC 2 -LidDC 2
        Set-Content -LiteralPath $file -Value $original -NoNewline

        Save-PowerSnapshot -File $file

        Get-Content -LiteralPath $file -Raw | Should -Be $original
    }

    It 'Enable-LidOverride sets lid 0/0 and standby 0/0 on the active scheme' {
        Mock Set-PowerValue { $script:SnapshotSeenByWrite = Test-Path -LiteralPath (Join-Path $TestDrive 'state\restore.json') }

        Enable-LidOverride -File $file

        $script:SnapshotSeenByWrite | Should -BeTrue
        Should -Invoke Set-PowerValue -Times 1 -Exactly -ParameterFilter {
            $Scheme -eq $Balanced -and $Setting -eq $Lid -and $AC -eq 0 -and $DC -eq 0
        }
        Should -Invoke Set-PowerValue -Times 1 -Exactly -ParameterFilter {
            $Scheme -eq $Balanced -and $Setting -eq $Standby -and $AC -eq 0 -and $DC -eq 0
        }
        Should -Invoke Set-ActiveScheme -Times 1 -Exactly -ParameterFilter { $Scheme -eq $Balanced }
    }

    It 'restore writes to the saved scheme even if another one is active' {
        New-Item -ItemType Directory -Path (Split-Path $file) -Force | Out-Null
        Set-Content -LiteralPath $file -Value (ConvertTo-SnapshotJson -Scheme $Other) -NoNewline

        Restore-PowerSettings -File $file | Should -BeTrue

        Should -Invoke Set-PowerValue -Times 1 -Exactly -ParameterFilter {
            $Scheme -eq $Other -and $Setting -eq $Lid -and $AC -eq 1 -and $DC -eq 1
        }
        Should -Invoke Set-PowerValue -Times 1 -Exactly -ParameterFilter {
            $Scheme -eq $Other -and $Setting -eq $Standby -and $AC -eq 1800 -and $DC -eq 900
        }
        Should -Invoke Set-PowerValue -Times 2 -Exactly
        Should -Invoke Set-ActiveScheme -Times 0 -Exactly
        Test-Path -LiteralPath $file | Should -BeFalse
    }

    It 'restore re-applies the active scheme when the saved scheme is the active one' {
        New-Item -ItemType Directory -Path (Split-Path $file) -Force | Out-Null
        Set-Content -LiteralPath $file -Value (ConvertTo-SnapshotJson -Scheme $Balanced) -NoNewline

        Restore-PowerSettings -File $file | Should -BeTrue

        Should -Invoke Set-ActiveScheme -Times 1 -Exactly -ParameterFilter { $Scheme -eq $Balanced }
    }

    It 'restore with no file does nothing and returns false' {
        Restore-PowerSettings -File $file | Should -BeFalse
        Should -Invoke Set-PowerValue -Times 0 -Exactly
        Should -Invoke Set-ActiveScheme -Times 0 -Exactly
    }

    It 'corrupt snapshot (<Case>) is renamed .bad and nothing is written' -ForEach @(
        @{ Case = 'empty file'; Content = '' }
        @{ Case = 'invalid JSON'; Content = '{"version":1,"scheme":' }
        @{ Case = 'missing scheme'; Content = '{"version":1,"lid":{"ac":1,"dc":1},"standby":{"ac":1800,"dc":900}}' }
        @{ Case = 'lid value above 3'; Content = '{"version":1,"scheme":"381b4222-f694-41f0-9685-ff5bb260df2e","lid":{"ac":7,"dc":1},"standby":{"ac":1800,"dc":900}}' }
        @{ Case = 'negative standby'; Content = '{"version":1,"scheme":"381b4222-f694-41f0-9685-ff5bb260df2e","lid":{"ac":1,"dc":1},"standby":{"ac":-5,"dc":900}}' }
    ) {
        New-Item -ItemType Directory -Path (Split-Path $file) -Force | Out-Null
        Set-Content -LiteralPath $file -Value $Content -NoNewline

        Restore-PowerSettings -File $file -WarningAction SilentlyContinue | Should -BeFalse

        Should -Invoke Set-PowerValue -Times 0 -Exactly
        Should -Invoke Set-ActiveScheme -Times 0 -Exactly
        Test-Path -LiteralPath $file | Should -BeFalse
        Test-Path -LiteralPath "$file.bad" | Should -BeTrue
        $script:RestoreFailed | Should -BeTrue
    }
}

Describe 'Test-PowerPolicy' {
    BeforeEach {
        $root = 'TestRegistry:\Policy'
        Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue
        $lidKey = "$root\PowerSettings\5CA83367-6E45-459F-A27B-476B1D01C936"
        $mdmKey = "$root\PolicyManager\Power"
    }

    It 'returns false when no policy exists' {
        Test-PowerPolicy -Path $lidKey -MdmPath $mdmKey | Should -BeFalse
    }

    It 'returns false when the MDM key holds only unrelated values' {
        New-Item -Path $mdmKey -Force | Out-Null
        New-ItemProperty -Path $mdmKey -Name 'AllowHibernate' -Value 1 -PropertyType DWord | Out-Null
        Test-PowerPolicy -Path $lidKey -MdmPath $mdmKey | Should -BeFalse
    }

    It 'returns true when a lid group policy value exists' {
        New-Item -Path $lidKey -Force | Out-Null
        New-ItemProperty -Path $lidKey -Name 'DCSettingIndex' -Value 1 -PropertyType DWord | Out-Null
        Test-PowerPolicy -Path $lidKey -MdmPath $mdmKey | Should -BeTrue
    }

    It 'returns true when an MDM lid or standby value exists' {
        New-Item -Path $mdmKey -Force | Out-Null
        New-ItemProperty -Path $mdmKey -Name 'StandbyTimeoutOnBattery' -Value 600 -PropertyType DWord | Out-Null
        Test-PowerPolicy -Path $lidKey -MdmPath $mdmKey | Should -BeTrue
    }
}

Describe 'Get-UiStrings' {
    It 'speaks French for <Culture>' -ForEach @(@{ Culture = 'fr-FR' }, @{ Culture = 'fr-CA' }) {
        (Get-UiStrings -Culture $Culture).Tip1 | Should -Be 'Staying Alive : désactivé'
    }

    It 'speaks English for <Culture>' -ForEach @(@{ Culture = 'en-US' }, @{ Culture = 'de-DE' }, @{ Culture = '' }) {
        (Get-UiStrings -Culture $Culture).Tip1 | Should -Be 'Staying Alive: off'
    }

    It 'has the same keys in both languages' {
        $en = @((Get-UiStrings -Culture 'en-US').Keys | Sort-Object)
        $fr = @((Get-UiStrings -Culture 'fr-FR').Keys | Sort-Object)
        $fr | Should -Be $en
        $en.Count | Should -Be 14
    }

    It 'keeps every <Culture> tooltip within 63 characters' -ForEach @(@{ Culture = 'en-US' }, @{ Culture = 'fr-FR' }) {
        $ui = Get-UiStrings -Culture $Culture
        foreach ($key in 'Tip1', 'Tip2', 'Tip3') { $ui[$key].Length | Should -BeLessOrEqual 63 }
    }
}

Describe 'New-StateIcon' {
    It 'draws state <State> at <Size> px' -ForEach @(
        foreach ($s in 1..3) { foreach ($z in 16, 20, 24, 32) { @{ State = $s; Size = $z } } }
    ) {
        $icon = New-StateIcon -State $State -Size $Size
        try {
            $icon | Should -Not -BeNullOrEmpty
            $icon.Width | Should -Be $Size
        }
        finally { $icon.Dispose() }
    }

    It 'paints state <State> pixel (<X>,<Y>) <Expect>' -ForEach @(
        @{ State = 1; X = 16; Y = 16; Expect = 'transparent' }
        @{ State = 1; X = 16; Y = 3; Expect = '138,136,134' }
        @{ State = 2; X = 16; Y = 28; Expect = '107,183,0' }
        @{ State = 3; X = 16; Y = 24; Expect = '107,183,0' }
        @{ State = 3; X = 16; Y = 2; Expect = '232,176,20' }
    ) {
        $icon = New-StateIcon -State $State -Size 32
        $bmp = New-Object System.Drawing.Bitmap 32, 32
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        try { $g.DrawIcon($icon, 0, 0); $c = $bmp.GetPixel($X, $Y) }
        finally { $g.Dispose(); $bmp.Dispose(); $icon.Dispose() }

        if ($Expect -eq 'transparent') { $c.A | Should -Be 0 }
        else { '{0},{1},{2}' -f $c.R, $c.G, $c.B | Should -Be $Expect }
    }
}

Describe 'ConvertTo-IcoBytes' {
    It 'writes one directory entry per size with the right dimensions' {
        $bitmaps = @(16, 48, 256 | ForEach-Object { New-StateBitmap -State 3 -Size $_ })
        try { $bytes = ConvertTo-IcoBytes -Bitmap $bitmaps } finally { $bitmaps | ForEach-Object { $_.Dispose() } }

        [BitConverter]::ToUInt16($bytes, 2) | Should -Be 1
        [BitConverter]::ToUInt16($bytes, 4) | Should -Be 3
        $bytes[6] | Should -Be 16
        $bytes[22] | Should -Be 48
        $bytes[38] | Should -Be 0
    }
}

Describe 'Initialize-Native' -Skip:($PSVersionTable.PSEdition -eq 'Core') {
    It 'compiles the native layer' {
        { Initialize-Native } | Should -Not -Throw
        'StayingAlive.Native' -as [type] | Should -Not -BeNullOrEmpty
    }

    It 'reads the active power scheme' {
        Initialize-Native
        Get-ActiveSchemeGuid | Should -BeOfType [guid]
    }
}
