<#
.SYNOPSIS
    Staying Alive: a tray icon that keeps your Windows PC awake, even with the lid closed.

.DESCRIPTION
    Left click cycles through three states (right click opens the menu):
      1. Off: grey ring. Windows behaves as usual.
      2. Awake: green check. Every 60 seconds a zero-pixel mouse move resets the Windows
         idle timer, so the PC stays active for your programs (chat apps, for example, keep
         showing you as available) and does not sleep on idle while your session is open. The cursor never moves.
      3. Awake, even with the lid closed: green check in a gold ring. Same as 2, and:
         closing the lid does nothing, idle sleep is set to Never (on battery and plugged
         in), and a "system required" power request keeps long jobs running with the
         screen off, even when the session is locked.
         Before changing anything, the original values and the power plan they belong to
         are saved to %LOCALAPPDATA%\StayingAlive\restore.json. They are put back when you
         leave state 3, quit, sign out or shut down, at the next launch after a crash, or
         with -Restore.

    No admin rights, no install required, nothing sent over the network.
    Project page: https://github.com/watimenace/staying-alive

.PARAMETER Restore
    Put back the saved power settings (if any) and exit. Used by the uninstaller.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File .\StayingAlive.ps1
#>
[CmdletBinding()]
param(
    [switch]$Restore
)

Set-StrictMode -Version 2.0
Add-Type -AssemblyName System.Windows.Forms, System.Drawing

$script:Version = '1.0.0'
$script:ProjectUrl = 'https://github.com/watimenace/staying-alive'
$script:RestoreFile = Join-Path $env:LOCALAPPDATA 'StayingAlive\restore.json'
$script:PowerRequestReason = 'Staying Alive: lid-closed mode'
$script:RestoreFailed = $false

# Power setting identifiers (subgroup / setting), documented by Microsoft.
$script:Power = @{
    SubButtons  = [guid]'4f971e89-eebd-4455-a8de-9e59040e7347'
    LidAction   = [guid]'5ca83367-6e45-459f-a27b-476b1d01c936'  # 0 = do nothing, 1 = sleep, 2 = hibernate, 3 = shut down
    SubSleep    = [guid]'238c9fa8-0aad-41ed-83f4-97be242c8f20'
    StandbyIdle = [guid]'29f6c1db-86da-48c5-9fdb-f2b67b1f44da'  # seconds before sleep, 0 = never
}

#region Texts -------------------------------------------------------------------------------

function Get-UiStrings {
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseSingularNouns', '', Justification = 'Returns a table of strings.')]
    [OutputType([hashtable])]
    param([string]$Culture = $PSUICulture)

    if ($Culture -like 'fr*') {
        return @{
            Tip1         = 'Staying Alive : désactivé'
            Tip2         = 'Staying Alive : actif'
            Tip3         = 'Staying Alive : actif, même capot fermé'
            Menu1        = '&Désactivé'
            Menu2        = '&Actif'
            Menu3        = 'Actif, même &capot fermé'
            Menu3Managed = 'Actif, même capot fermé (géré par votre organisation)'
            MenuProject  = '&Page du projet'
            MenuQuit     = '&Quitter'
            LidRefused   = 'Windows a refusé de changer le réglage du capot : {0}'
            Battery      = 'Batterie à {0} % : le mode capot fermé reste coupé sous 11 %.'
            BagWarning   = 'Le PC continue de tourner capot fermé. Ne le rangez pas dans un sac : il pourrait chauffer.'
            RestoreBad   = 'Les réglages d''alimentation enregistrés n''ont pas pu être remis. Vérifiez-les (voir la page du projet).'
            Title        = 'Staying Alive'
        }
    }
    @{
        Tip1         = 'Staying Alive: off'
        Tip2         = 'Staying Alive: awake'
        Tip3         = 'Staying Alive: awake, even with the lid closed'
        Menu1        = '&Off'
        Menu2        = '&Awake'
        Menu3        = 'Awake, even with the &lid closed'
        Menu3Managed = 'Awake, even with the lid closed (managed by your organization)'
        MenuProject  = '&Project page'
        MenuQuit     = '&Quit'
        LidRefused   = 'Windows refused to change the lid setting: {0}'
        Battery      = 'Battery at {0} %: the lid-closed mode stays off below 11 %.'
        BagWarning   = 'The PC keeps running with the lid closed. Don''t put it in a bag: it could overheat.'
        RestoreBad   = 'The saved power settings could not be put back. Please check them (see the project page).'
        Title        = 'Staying Alive'
    }
}

#endregion
#region Windows calls (thin wrappers, replaced by mocks in the tests) ------------------------

function Initialize-Native {
    if ('StayingAlive.Native' -as [type]) { return }
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;

namespace StayingAlive {
    public static class Native {
        [DllImport("powrprof.dll")] static extern uint PowerGetActiveScheme(IntPtr root, out IntPtr scheme);
        [DllImport("powrprof.dll")] static extern uint PowerSetActiveScheme(IntPtr root, ref Guid scheme);
        [DllImport("powrprof.dll")] static extern uint PowerReadACValueIndex(IntPtr root, ref Guid scheme, ref Guid sub, ref Guid setting, out uint value);
        [DllImport("powrprof.dll")] static extern uint PowerReadDCValueIndex(IntPtr root, ref Guid scheme, ref Guid sub, ref Guid setting, out uint value);
        [DllImport("powrprof.dll")] static extern uint PowerWriteACValueIndex(IntPtr root, ref Guid scheme, ref Guid sub, ref Guid setting, uint value);
        [DllImport("powrprof.dll")] static extern uint PowerWriteDCValueIndex(IntPtr root, ref Guid scheme, ref Guid sub, ref Guid setting, uint value);
        [DllImport("kernel32.dll")] static extern IntPtr LocalFree(IntPtr p);

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        struct ReasonContext {
            public uint Version;
            public uint Flags;
            [MarshalAs(UnmanagedType.LPWStr)] public string SimpleReasonString;
        }
        [DllImport("kernel32.dll", SetLastError = true)] static extern IntPtr PowerCreateRequest(ref ReasonContext context);
        [DllImport("kernel32.dll", SetLastError = true)] static extern bool PowerSetRequest(IntPtr request, int type);
        [DllImport("kernel32.dll", SetLastError = true)] static extern bool PowerClearRequest(IntPtr request, int type);
        [DllImport("kernel32.dll", SetLastError = true)] static extern bool CloseHandle(IntPtr handle);
        [DllImport("user32.dll")] static extern void mouse_event(uint flags, int dx, int dy, uint data, IntPtr extra);
        [DllImport("user32.dll")] static extern bool SetProcessDPIAware();

        const int PowerRequestSystemRequired = 1;
        static IntPtr request = IntPtr.Zero;

        static void Check(uint code, string what) {
            if (code != 0) throw new InvalidOperationException(what + " failed with code " + code);
        }

        public static Guid GetActiveScheme() {
            IntPtr p;
            Check(PowerGetActiveScheme(IntPtr.Zero, out p), "PowerGetActiveScheme");
            try { return (Guid)Marshal.PtrToStructure(p, typeof(Guid)); } finally { LocalFree(p); }
        }

        public static void SetActiveScheme(Guid scheme) {
            Check(PowerSetActiveScheme(IntPtr.Zero, ref scheme), "PowerSetActiveScheme");
        }

        public static uint[] ReadValue(Guid scheme, Guid sub, Guid setting) {
            uint ac, dc;
            Check(PowerReadACValueIndex(IntPtr.Zero, ref scheme, ref sub, ref setting, out ac), "PowerReadACValueIndex");
            Check(PowerReadDCValueIndex(IntPtr.Zero, ref scheme, ref sub, ref setting, out dc), "PowerReadDCValueIndex");
            return new uint[] { ac, dc };
        }

        public static void WriteValue(Guid scheme, Guid sub, Guid setting, uint ac, uint dc) {
            Check(PowerWriteACValueIndex(IntPtr.Zero, ref scheme, ref sub, ref setting, ac), "PowerWriteACValueIndex");
            Check(PowerWriteDCValueIndex(IntPtr.Zero, ref scheme, ref sub, ref setting, dc), "PowerWriteDCValueIndex");
        }

        // A zero-pixel relative move: the cursor stays put, the idle timer resets.
        public static void Nudge() { mouse_event(0x0001, 0, 0, 0, IntPtr.Zero); }

        public static void DpiAware() { SetProcessDPIAware(); }

        // Shown by "powercfg /requests" under SYSTEM while active.
        public static void SystemRequired(bool on, string reason) {
            if (on) {
                if (request == IntPtr.Zero) {
                    ReasonContext ctx = new ReasonContext { Version = 0, Flags = 1, SimpleReasonString = reason };
                    IntPtr h = PowerCreateRequest(ref ctx);
                    if (h == IntPtr.Zero || h == new IntPtr(-1)) throw new InvalidOperationException("PowerCreateRequest failed with code " + Marshal.GetLastWin32Error());
                    request = h;
                }
                if (!PowerSetRequest(request, PowerRequestSystemRequired)) throw new InvalidOperationException("PowerSetRequest failed with code " + Marshal.GetLastWin32Error());
            } else if (request != IntPtr.Zero) {
                PowerClearRequest(request, PowerRequestSystemRequired);
                CloseHandle(request);
                request = IntPtr.Zero;
            }
        }
    }
}
'@
}

function Initialize-EndSessionWindow {
    # Kept apart from Initialize-Native: it needs Windows Forms, the rest does not.
    if ('StayingAlive.EndSessionWindow' -as [type]) { return }
    Add-Type -ReferencedAssemblies System.Windows.Forms -TypeDefinition @'
using System;
using System.Windows.Forms;

namespace StayingAlive {
    // Hidden top-level window: the only reliable way for a tray app to hear about sign-out,
    // restart and shutdown before Windows ends the process.
    public class EndSessionWindow : NativeWindow, IDisposable {
        public event EventHandler SessionEnding;
        public EndSessionWindow() { CreateHandle(new CreateParams()); }
        protected override void WndProc(ref Message m) {
            if (m.Msg == 0x0016 && m.WParam != IntPtr.Zero) {   // WM_ENDSESSION, session really ends
                EventHandler handler = SessionEnding;
                if (handler != null) handler(this, EventArgs.Empty);
            }
            base.WndProc(ref m);
        }
        public void Dispose() { DestroyHandle(); }
    }
}
'@
}

function Get-ActiveSchemeGuid {
    [OutputType([guid])]
    param()
    [StayingAlive.Native]::GetActiveScheme()
}

function Get-PowerValue {
    param([guid]$Scheme, [guid]$SubGroup, [guid]$Setting)
    $v = [StayingAlive.Native]::ReadValue($Scheme, $SubGroup, $Setting)
    [pscustomobject]@{ AC = $v[0]; DC = $v[1] }
}

function Set-PowerValue {
    param([guid]$Scheme, [guid]$SubGroup, [guid]$Setting, [uint32]$AC, [uint32]$DC)
    [StayingAlive.Native]::WriteValue($Scheme, $SubGroup, $Setting, $AC, $DC)
}

function Set-ActiveScheme {
    param([guid]$Scheme)
    # Re-applying the active plan makes Windows pick up the values just written.
    [StayingAlive.Native]::SetActiveScheme($Scheme)
}

function Send-ZeroMouseMove { [StayingAlive.Native]::Nudge() }

function Enable-SystemRequired {
    param([string]$Reason = $script:PowerRequestReason)
    [StayingAlive.Native]::SystemRequired($true, $Reason)
}

function Disable-SystemRequired {
    if ('StayingAlive.Native' -as [type]) { [StayingAlive.Native]::SystemRequired($false, $null) }
}

function Get-BatteryStatus {
    $p = [System.Windows.Forms.SystemInformation]::PowerStatus
    $percent = if ($p.BatteryLifePercent -ge 0 -and $p.BatteryLifePercent -le 1) { [int][math]::Round($p.BatteryLifePercent * 100) } else { $null }
    [pscustomobject]@{
        OnBattery = ($p.PowerLineStatus -eq [System.Windows.Forms.PowerLineStatus]::Offline)
        Percent   = $percent
    }
}

#endregion
#region Rules ---------------------------------------------------------------------------------

# Group policy or MDM settings that would override the lid action or the sleep timeout.
function Test-PowerPolicy {
    [OutputType([bool])]
    param(
        [string[]]$Path = @(
            'HKLM:\SOFTWARE\Policies\Microsoft\Power\PowerSettings\5CA83367-6E45-459F-A27B-476B1D01C936'
            'HKLM:\SOFTWARE\Policies\Microsoft\Power\PowerSettings\29F6C1DB-86DA-48C5-9FDB-F2B67B1F44DA'
        ),
        [string]$MdmPath = 'HKLM:\SOFTWARE\Microsoft\PolicyManager\current\device\Power',
        [string[]]$MdmValue = @('SelectLidCloseActionOnBattery', 'SelectLidCloseActionPluggedIn', 'StandbyTimeoutOnBattery', 'StandbyTimeoutPluggedIn')
    )
    foreach ($key in $Path) {
        $item = Get-Item -LiteralPath $key -ErrorAction SilentlyContinue
        if ($item -and $item.ValueCount -gt 0) { return $true }
    }
    $mdm = Get-Item -LiteralPath $MdmPath -ErrorAction SilentlyContinue
    if ($mdm) {
        foreach ($name in $MdmValue) { if ($mdm.GetValueNames() -contains $name) { return $true } }
    }
    $false
}

function Resolve-TargetState {
    [OutputType([int])]
    param([int]$Requested, [bool]$PolicyManaged, [pscustomobject]$Battery)
    if ($Requested -ne 3) { return $Requested }
    if ($PolicyManaged) { return 2 }
    if ($Battery -and $Battery.OnBattery -and $null -ne $Battery.Percent -and $Battery.Percent -le 10) { return 2 }
    3
}

function Get-NextState {
    [OutputType([int])]
    param([int]$Current, [bool]$LidAvailable)
    $last = if ($LidAvailable) { 3 } else { 2 }
    if ($Current -ge $last) { 1 } else { $Current + 1 }
}

#endregion
#region Save, override, restore ----------------------------------------------------------

function Save-PowerSnapshot {
    param([string]$File = $script:RestoreFile)
    # Written once: a file left by a crash holds the real originals and must survive.
    if (Test-Path -LiteralPath $File) { return }

    $scheme = Get-ActiveSchemeGuid
    $lid = Get-PowerValue -Scheme $scheme -SubGroup $script:Power.SubButtons -Setting $script:Power.LidAction
    $standby = Get-PowerValue -Scheme $scheme -SubGroup $script:Power.SubSleep -Setting $script:Power.StandbyIdle
    $json = [ordered]@{
        version = 1
        scheme  = $scheme.ToString()
        lid     = [ordered]@{ ac = [long]$lid.AC; dc = [long]$lid.DC }
        standby = [ordered]@{ ac = [long]$standby.AC; dc = [long]$standby.DC }
        savedAt = (Get-Date).ToUniversalTime().ToString('o')
    } | ConvertTo-Json -Compress

    $dir = Split-Path -Parent $File
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $tmp = "$File.tmp"
    [IO.File]::WriteAllText($tmp, $json, (New-Object Text.UTF8Encoding($false)))
    Move-Item -LiteralPath $tmp -Destination $File -Force
}

function Enable-LidOverride {
    param([string]$File = $script:RestoreFile)
    Save-PowerSnapshot -File $File
    $scheme = Get-ActiveSchemeGuid
    Set-PowerValue -Scheme $scheme -SubGroup $script:Power.SubButtons -Setting $script:Power.LidAction -AC 0 -DC 0
    Set-PowerValue -Scheme $scheme -SubGroup $script:Power.SubSleep -Setting $script:Power.StandbyIdle -AC 0 -DC 0
    Set-ActiveScheme -Scheme $scheme
}

function Test-SnapshotValue {
    param($Value, [long]$Max)
    ($Value -is [int] -or $Value -is [long]) -and $Value -ge 0 -and $Value -le $Max
}

function Restore-PowerSettings {
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseSingularNouns', '', Justification = 'Restores several settings.')]
    [OutputType([bool])]
    param([string]$File = $script:RestoreFile)

    if (-not (Test-Path -LiteralPath $File)) { return $false }

    $snapshot = $null
    $scheme = [guid]::Empty
    try { $snapshot = Get-Content -LiteralPath $File -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop } catch { $snapshot = $null }

    $valid = $false
    if ($snapshot -and $snapshot.PSObject.Properties['scheme'] -and $snapshot.PSObject.Properties['lid'] -and $snapshot.PSObject.Properties['standby'] -and
        [guid]::TryParse([string]$snapshot.scheme, [ref]$scheme)) {
        $valid = (Test-SnapshotValue $snapshot.lid.ac 3) -and (Test-SnapshotValue $snapshot.lid.dc 3) -and
            (Test-SnapshotValue $snapshot.standby.ac ([uint32]::MaxValue)) -and (Test-SnapshotValue $snapshot.standby.dc ([uint32]::MaxValue))
    }

    if ($valid) {
        try {
            Set-PowerValue -Scheme $scheme -SubGroup $script:Power.SubButtons -Setting $script:Power.LidAction -AC $snapshot.lid.ac -DC $snapshot.lid.dc
            Set-PowerValue -Scheme $scheme -SubGroup $script:Power.SubSleep -Setting $script:Power.StandbyIdle -AC $snapshot.standby.ac -DC $snapshot.standby.dc
            if ($scheme -eq (Get-ActiveSchemeGuid)) { Set-ActiveScheme -Scheme $scheme }
            Remove-Item -LiteralPath $File -Force
            return $true
        }
        catch { Write-Warning "Staying Alive could not put back the power settings: $($_.Exception.Message)" }
    }
    else { Write-Warning "Staying Alive ignored an unreadable restore file: $File" }

    # Never retry forever with a file we cannot use: keep it aside for diagnosis.
    Move-Item -LiteralPath $File -Destination "$File.bad" -Force
    $script:RestoreFailed = $true
    $false
}

#endregion
#region Tray icon ------------------------------------------------------------------------------

function New-StateBitmap {
    [OutputType([System.Drawing.Bitmap])]
    param([int]$State, [int]$Size = 32)

    $green = [System.Drawing.Color]::FromArgb(107, 183, 0)
    $gold = [System.Drawing.Color]::FromArgb(232, 176, 20)
    $grey = [System.Drawing.Color]::FromArgb(138, 136, 134)
    $white = [System.Drawing.Color]::White

    $bmp = New-Object System.Drawing.Bitmap $Size, $Size
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $tools = New-Object System.Collections.Generic.List[IDisposable]
    try {
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $g.ScaleTransform($Size / 32, $Size / 32)   # drawn on a 32 x 32 grid
        $pt = { param($x, $y) New-Object System.Drawing.PointF $x, $y }
        switch ($State) {
            1 {
                $pen = New-Object System.Drawing.Pen $grey, 4; $tools.Add($pen)
                $g.DrawEllipse($pen, 3, 3, 26, 26)
            }
            2 {
                $fill = New-Object System.Drawing.SolidBrush $green; $tools.Add($fill)
                $pen = New-Object System.Drawing.Pen $white, 4; $tools.Add($pen)
                $g.FillEllipse($fill, 1, 1, 30, 30)
                $g.DrawLines($pen, [System.Drawing.PointF[]]@((& $pt 8 16), (& $pt 14 22), (& $pt 24 10)))
            }
            default {
                $ring = New-Object System.Drawing.SolidBrush $gold; $tools.Add($ring)
                $fill = New-Object System.Drawing.SolidBrush $green; $tools.Add($fill)
                $pen = New-Object System.Drawing.Pen $white, 3.5; $tools.Add($pen)
                $g.FillEllipse($ring, 0, 0, 32, 32)
                $g.FillEllipse($fill, 5, 5, 22, 22)
                $g.DrawLines($pen, [System.Drawing.PointF[]]@((& $pt 10 16), (& $pt 14 20), (& $pt 22 12)))
            }
        }
    }
    finally {
        $tools | ForEach-Object { $_.Dispose() }
        $g.Dispose()
    }
    $bmp
}

# One icon image in the classic format: 32-bit BGRA rows bottom-up, then an empty AND mask.
function ConvertTo-DibBytes {
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseSingularNouns', '', Justification = 'Returns a byte array.')]
    [OutputType([byte[]])]
    param([System.Drawing.Bitmap]$Bitmap)

    $w = $Bitmap.Width; $h = $Bitmap.Height
    $rect = New-Object System.Drawing.Rectangle 0, 0, $w, $h
    $data = $Bitmap.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    try {
        $pixels = New-Object byte[] ($w * $h * 4)
        [Runtime.InteropServices.Marshal]::Copy($data.Scan0, $pixels, 0, $pixels.Length)
    }
    finally { $Bitmap.UnlockBits($data) }

    $maskRow = [int]([math]::Ceiling($w / 32.0) * 4)
    $ms = New-Object System.IO.MemoryStream
    $bw = New-Object System.IO.BinaryWriter $ms
    $bw.Write([uint32]40); $bw.Write([int32]$w); $bw.Write([int32]($h * 2))      # BITMAPINFOHEADER, height x2 for the mask
    $bw.Write([uint16]1); $bw.Write([uint16]32); $bw.Write([uint32]0)
    $bw.Write([uint32]($pixels.Length + $maskRow * $h))
    $bw.Write([int32]0); $bw.Write([int32]0); $bw.Write([uint32]0); $bw.Write([uint32]0)
    for ($y = $h - 1; $y -ge 0; $y--) { $bw.Write($pixels, $y * $w * 4, $w * 4) }
    $bw.Write((New-Object byte[] ($maskRow * $h)))
    $bw.Flush()
    , $ms.ToArray()
}

# Packs bitmaps into the bytes of an .ico file: classic images below 64 px, PNG from 64 px up.
function ConvertTo-IcoBytes {
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseSingularNouns', '', Justification = 'Returns a byte array.')]
    [OutputType([byte[]])]
    param([System.Drawing.Bitmap[]]$Bitmap)

    $images = @(foreach ($b in $Bitmap) {
            if ($b.Width -lt 64) { , (ConvertTo-DibBytes -Bitmap $b) }
            else {
                $ms = New-Object System.IO.MemoryStream
                $b.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
                , $ms.ToArray()
            }
        })
    $out = New-Object System.IO.MemoryStream
    $w = New-Object System.IO.BinaryWriter $out
    $w.Write([uint16]0); $w.Write([uint16]1); $w.Write([uint16]$images.Count)   # header: icon file, N images
    $offset = 6 + 16 * $images.Count
    for ($i = 0; $i -lt $images.Count; $i++) {
        $dim = if ($Bitmap[$i].Width -ge 256) { 0 } else { $Bitmap[$i].Width }      # 0 means 256
        $w.Write([byte]$dim); $w.Write([byte]$dim); $w.Write([byte]0); $w.Write([byte]0)
        $w.Write([uint16]1); $w.Write([uint16]32); $w.Write([uint32]$images[$i].Length); $w.Write([uint32]$offset)
        $offset += $images[$i].Length
    }
    foreach ($img in $images) { $w.Write($img) }
    $w.Flush()
    , $out.ToArray()
}

function New-StateIcon {
    [OutputType([System.Drawing.Icon])]
    param([int]$State, [int]$Size = 32)
    # Built from in-memory .ico bytes: the Icon owns its handle, nothing to free by hand.
    $bmp = New-StateBitmap -State $State -Size $Size
    try { $bytes = ConvertTo-IcoBytes -Bitmap $bmp } finally { $bmp.Dispose() }
    New-Object System.Drawing.Icon (New-Object System.IO.MemoryStream (, $bytes)), $Size, $Size
}

#endregion
#region App -----------------------------------------------------------------------------------

function Show-Balloon {
    param([string]$Text, [System.Windows.Forms.ToolTipIcon]$Kind = [System.Windows.Forms.ToolTipIcon]::Info)
    $script:App.Tray.ShowBalloonTip(8000, $script:App.Ui.Title, $Text, $Kind)
}

function Invoke-Restore {
    [void](Restore-PowerSettings)
    if ($script:RestoreFailed) {
        $script:RestoreFailed = $false
        if ($script:App) { Show-Balloon -Text $script:App.Ui.RestoreBad -Kind Warning }
    }
}

function Set-AppState {
    param([int]$State)
    $app = $script:App
    $ui = $app.Ui

    # Already lid-closed: a second snapshot is impossible (the file exists), so overriding
    # again could write "do nothing" into another power plan with nothing to put it back.
    if ($State -eq 3 -and $app.Current -eq 3) { return }

    if ($State -eq 3) {
        $battery = Get-BatteryStatus
        $State = Resolve-TargetState -Requested 3 -PolicyManaged $app.Policy -Battery $battery
        if ($State -ne 3 -and -not $app.Policy) { Show-Balloon -Text ($ui.Battery -f $battery.Percent) -Kind Warning }
    }

    if ($State -eq 3) {
        try {
            Enable-LidOverride
            Enable-SystemRequired
            if (-not $app.BagShown) { $app.BagShown = $true; Show-Balloon -Text $ui.BagWarning }
        }
        catch {
            $message = $_.Exception.Message
            Invoke-Restore
            Disable-SystemRequired
            $State = 2
            Show-Balloon -Text ($ui.LidRefused -f $message) -Kind Warning
        }
    }
    else {
        Invoke-Restore
        Disable-SystemRequired
    }

    $app.Current = $State
    for ($i = 1; $i -le 3; $i++) { $app.Items[$i].Checked = ($i -eq $State) }
    $app.Timer.Enabled = $State -gt 1
    if ($State -gt 1) { Send-ZeroMouseMove }
    $app.Tray.Icon = $app.Icons[$State]
    $app.Tray.Text = $ui["Tip$State"]
}

function Start-AppTray {
    # Show the icon first: ShowBalloonTip does nothing on a hidden NotifyIcon, and the
    # startup restore below may need to warn that settings left by a crash could not be put back.
    $app = $script:App
    $app.Tray.Icon = $app.Icons[1]
    $app.Tray.Text = $app.Ui.Tip1
    $app.Tray.Visible = $true
    Set-AppState -State 1
}

function Step-AppState {
    $app = $script:App
    $next = Get-NextState -Current $app.Current -LidAvailable (-not $app.Policy)
    if ($next -eq 3) {
        $battery = Get-BatteryStatus
        if ((Resolve-TargetState -Requested 3 -PolicyManaged $false -Battery $battery) -ne 3) {
            Show-Balloon -Text ($app.Ui.Battery -f $battery.Percent) -Kind Warning
            $next = Get-NextState -Current 3 -LidAvailable $true
        }
    }
    Set-AppState -State $next
}

function Start-StayingAlive {
    param()

    $mutex = New-Object System.Threading.Mutex($false, 'Local\StayingAlive')
    if (-not $mutex.WaitOne(0)) { $mutex.Dispose(); return }   # already running

    $app = $null
    try {
        Initialize-Native
        Initialize-EndSessionWindow
        [StayingAlive.Native]::DpiAware()
        [System.Windows.Forms.Application]::EnableVisualStyles()

        $size = [System.Windows.Forms.SystemInformation]::SmallIconSize.Width
        $app = @{
            Ui       = Get-UiStrings
            Policy   = Test-PowerPolicy
            Current  = 1
            BagShown = $false
            Icons    = @{ 1 = (New-StateIcon -State 1 -Size $size); 2 = (New-StateIcon -State 2 -Size $size); 3 = (New-StateIcon -State 3 -Size $size) }
            Tray     = New-Object System.Windows.Forms.NotifyIcon
            Timer    = New-Object System.Windows.Forms.Timer
            Items    = @{}
            Session  = New-Object StayingAlive.EndSessionWindow
        }
        $script:App = $app
        $ui = $app.Ui

        $menu = New-Object System.Windows.Forms.ContextMenuStrip
        $app.Items[1] = $menu.Items.Add($ui.Menu1)
        $app.Items[2] = $menu.Items.Add($ui.Menu2)
        $app.Items[3] = $menu.Items.Add($ui.Menu3)
        $app.Items[1].add_Click({ Set-AppState -State 1 })
        $app.Items[2].add_Click({ Set-AppState -State 2 })
        $app.Items[3].add_Click({ Set-AppState -State 3 })
        if ($app.Policy) { $app.Items[3].Text = $ui.Menu3Managed; $app.Items[3].Enabled = $false }
        [void]$menu.Items.Add('-')
        $menu.Items.Add($ui.MenuProject).add_Click({ Start-Process $script:ProjectUrl })
        $menu.Items.Add($ui.MenuQuit).add_Click({
                Set-AppState -State 1
                $script:App.Tray.Visible = $false
                [System.Windows.Forms.Application]::Exit()
            })
        $app.Tray.ContextMenuStrip = $menu
        $app.Tray.add_MouseClick({ if ($_.Button -eq [System.Windows.Forms.MouseButtons]::Left) { Step-AppState } })

        $app.Timer.Interval = 60000
        $app.Timer.add_Tick({
                Send-ZeroMouseMove
                if ($script:App.Current -eq 3) {
                    $battery = Get-BatteryStatus
                    if ((Resolve-TargetState -Requested 3 -PolicyManaged $false -Battery $battery) -ne 3) {
                        Set-AppState -State 2
                        Show-Balloon -Text ($script:App.Ui.Battery -f $battery.Percent) -Kind Warning
                    }
                }
            })

        $app.Session.add_SessionEnding({ Invoke-Restore; Disable-SystemRequired })

        Start-AppTray   # also puts back settings left by a crash
        [System.Windows.Forms.Application]::Run()
    }
    finally {
        [void](Restore-PowerSettings)
        Disable-SystemRequired
        if ($app) {
            $app.Timer.Dispose()
            $app.Tray.Visible = $false
            $app.Tray.Dispose()
            $app.Session.Dispose()
            $app.Icons.Values | ForEach-Object { $_.Dispose() }
        }
        $mutex.ReleaseMutex()
        $mutex.Dispose()
    }
}

#endregion

# Run only when started as a script, not when dot-sourced by the tests or the build.
if ($MyInvocation.InvocationName -ne '.') {
    if ($Restore) {
        Initialize-Native
        [void](Restore-PowerSettings)
        return
    }
    Start-StayingAlive
}
