<#
.SYNOPSIS
    Writes the explanatory images used by the README and the site, in English and
    French, light and dark: tray-states, diagram-states, diagram-lid, diagram-restore.
.DESCRIPTION
    Each image has one drawing below and one set of strings per language. Colours come
    from the identity (docs/assets/css/tokens.css). Output: docs/assets/img/<name>[-fr][-dark].svg,
    UTF-8 without BOM, LF. Run it again after changing a string or a colour here; a test
    checks that the committed files match.
#>
param(
    [string]$OutDir   # default: docs/assets/img
)

Set-StrictMode -Version 3.0
$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
if (-not $OutDir) { $OutDir = Join-Path $root 'docs\assets\img' }

$Inv = [Globalization.CultureInfo]::InvariantCulture
function N([double]$v) { $v.ToString('0.###', $Inv) }
function Esc([string]$s) { [Security.SecurityElement]::Escape($s) }

$FontDisplay = '"Barlow Condensed","Bahnschrift Condensed",Bahnschrift,"Arial Narrow",sans-serif'
$FontBody = '"Segoe UI Variable Text","Segoe UI",system-ui,-apple-system,BlinkMacSystemFont,Roboto,sans-serif'

$Themes = [ordered]@{
    light = @{
        text = '#142B5C'; muted = '#46526E'; line = '#142B5C'; chip = '#142B5C'
        c0 = '#F1F2EE'; e0 = 'none'; t0 = '#142B5C'
        c1 = '#E4F1CF'; e1 = 'none'; t1 = '#142B5C'
        c2 = '#142B5C'; e2 = 'none'; t2 = '#FFFFFF'
        go = '#6BB700'; tg = '#142B5C'
    }
    dark  = @{
        text = '#FFFFFF'; muted = '#B9C3D8'; line = '#B9C3D8'; chip = '#B9C3D8'
        c0 = '#0F2149'; e0 = '#2C4579'; t0 = '#FFFFFF'
        c1 = '#0F2149'; e1 = '#6BB700'; t1 = '#FFFFFF'
        c2 = '#0A1633'; e2 = '#E8B014'; t2 = '#FFFFFF'
        go = '#6BB700'; tg = '#142B5C'
    }
}

function Get-Style($t) {
    ".d{font-family:$FontDisplay;font-weight:700;font-stretch:condensed}" +
    ".b{font-family:$FontBody}" +
    ".t{fill:$($t.text)}.m{fill:$($t.muted)}" +
    ".c0{fill:$($t.c0);stroke:$($t.e0);stroke-width:3}.t0{fill:$($t.t0)}" +
    ".c1{fill:$($t.c1);stroke:$($t.e1);stroke-width:3}.t1{fill:$($t.t1)}" +
    ".c2{fill:$($t.c2);stroke:$($t.e2);stroke-width:3}.t2{fill:$($t.t2)}" +
    ".cg{fill:$($t.go)}.tg{fill:$($t.tg)}" +
    ".cc{fill:none;stroke:$($t.chip);stroke-width:3}" +
    ".ln{fill:none;stroke:$($t.line);stroke-width:8;stroke-linejoin:miter}" +
    ".ah{fill:$($t.line)}" +
    ".mk{stroke:$($t.line);stroke-width:3}" +
    ".pu{fill:none;stroke:#6BB700;stroke-width:7;stroke-linejoin:miter}" +
    ".fl{fill:none;stroke:#8A8886;stroke-width:7}"
}

function Text([double]$x, [double]$y, [string]$class, [double]$size, [string]$s, [string]$anchor) {
    $a = if ($anchor) { " text-anchor=`"$anchor`"" } else { '' }
    "<text x=`"$(N $x)`" y=`"$(N $y)`" class=`"$class`" font-size=`"$(N $size)`"$a>$(Esc $s)</text>"
}

# Card with an optional 3 px edge drawn inside its box.
function Card([double]$x, [double]$y, [double]$w, [double]$h, [string]$class) {
    "<rect x=`"$(N ($x + 1.5))`" y=`"$(N ($y + 1.5))`" width=`"$(N ($w - 3))`" height=`"$(N ($h - 3))`" rx=`"6`" class=`"$class`"/>"
}

# The tray icons, geometry of StayingAlive.ps1 (32 x 32 grid).
function Icon([int]$State, [double]$x, [double]$y, [double]$Size) {
    $g = "<g transform=`"translate($(N $x) $(N $y)) scale($(N ($Size / 32)))`">"
    switch ($State) {
        1 { $g + '<circle cx="16" cy="16" r="13" fill="none" stroke="#8A8886" stroke-width="4"/></g>' }
        2 { $g + '<circle cx="16" cy="16" r="15" fill="#6BB700"/><polyline points="8,16 14,22 24,10" fill="none" stroke="#FFFFFF" stroke-width="4"/></g>' }
        3 { $g + '<circle cx="16" cy="16" r="16" fill="#E8B014"/><circle cx="16" cy="16" r="11" fill="#6BB700"/><polyline points="10,16 14,20 22,12" fill="none" stroke="#FFFFFF" stroke-width="3.5"/></g>' }
    }
}

function ArrowRight([double]$x1, [double]$x2, [double]$y) {
    "<path d=`"M$(N $x1),$(N $y) H$(N ($x2 - 14))`" class=`"ln`"/>" +
    "<path d=`"M$(N ($x2 - 18)),$(N ($y - 14)) L$(N $x2),$(N $y) L$(N ($x2 - 18)),$(N ($y + 14)) Z`" class=`"ah`"/>"
}

function ArrowDown([double]$x, [double]$y1, [double]$y2) {
    "<path d=`"M$(N $x),$(N $y1) V$(N ($y2 - 14))`" class=`"ln`"/>" +
    "<path d=`"M$(N ($x - 12)),$(N ($y2 - 16)) L$(N $x),$(N $y2) L$(N ($x + 12)),$(N ($y2 - 16)) Z`" class=`"ah`"/>"
}

# One heartbeat on a baseline, as in the site hero.
function Beat([double]$x, [double]$b) {
    "H$(N $x) L$(N ($x + 10)),$(N ($b + 8)) L$(N ($x + 22)),$(N ($b - 34)) L$(N ($x + 34)),$(N ($b + 18)) L$(N ($x + 44)),$(N $b)"
}

$Strings = @{
    en = @{
        trayTitle = 'The three Staying Alive tray icons'
        trayDesc  = '1 Off: a grey ring, Windows as usual. 2 Awake: a green disc with a white check, your status stays Available. 3 Lid closed too: the same check inside a gold ring, the PC keeps running with the lid closed.'
        name      = 'Off', 'Awake', 'Lid closed too'
        traySub   = 'Windows as usual', 'Status stays Available', 'Runs with the lid closed'

        statesTitle = 'Left click cycles through three states'
        statesDesc  = '1 Off: Windows as usual. 2 Awake: a zero-pixel mouse nudge every 60 seconds keeps your status Available and the PC awake. 3 Lid closed too: closing the lid does nothing and sleep is set to Never; the original settings are saved first. Clicking again goes back to Off and restores the settings.'
        statesLines = @(@('Windows as usual.'), @('A zero-pixel nudge every', '60 s keeps your status', 'Available and the PC up.'), @('Closing the lid does', 'nothing, sleep is Never.', 'Settings saved first.'))
        statesBack  = 'Click again: back to Off, settings restored'

        lidTitle   = 'What happens when you close the lid'
        lidDesc    = 'Two timelines. Windows default: when the lid closes, the PC sleeps, jobs freeze and chat shows you as Away. Staying Alive third state: when the lid closes, the screen turns off but the PC keeps running and jobs continue. Leaving the third state restores the original settings.'
        lidMark    = 'Lid closed'
        lidRowA    = 'Windows default'
        lidRowASub = 'lid closed = sleep'
        lidRowAText = 'Sleeps: jobs freeze, chat shows Away.'
        lidRowB    = 'Staying Alive'
        lidRowBSub = 'state 3'
        lidRowBText = 'Screen off: jobs keep running.'
        lidFoot    = 'Leave state 3 and the original lid and sleep settings come back.'

        restTitle = 'How your power settings are saved and put back'
        restDesc  = '1 Save: the lid action and sleep timeout, with their power plan, are written to restore.json, which is never overwritten. 2 Change: the lid does nothing, sleep is set to Never, and a power request keeps jobs running. Then one of three things happens: you leave the third state (a click, or battery at 10 %), you quit or the session ends, or the tool crashes or the PC loses power. 3 Restore: the saved values go back to the saved power plan, at once or at the next start after a crash, and restore.json is deleted.'
        restSave  = 'Save the originals'
        restSaveLines = 'Lid action and sleep timeout,', 'with their power plan, go to', 'restore.json, never overwritten.'
        restChange = 'Change them'
        restChangeLines = 'Lid: do nothing. Sleep: Never.', 'A power request keeps jobs', 'running, screen off or locked.'
        restEvents = @(@('Leave state 3', 'a click, or battery at 10 %'), @('Quit or session end', 'sign out, restart, shut down'), @('Crash or power loss', 'restored at the next start'))
        restRestore = 'Restore'
        restRestoreLines = 'The saved values go back to the saved power plan, even if another plan is now active.', 'Then restore.json is deleted.'
        restFoot = 'A damaged restore.json is renamed restore.json.bad, a warning is shown and nothing is written.'
    }
    fr = @{
        trayTitle = 'Les trois icônes de Staying Alive'
        trayDesc  = "1 Désactivé : un anneau gris, Windows comme d’habitude. 2 Actif : un disque vert avec un validé blanc, votre statut reste Disponible. 3 Même capot fermé : le même validé dans un anneau doré, le PC continue de tourner capot fermé."
        name      = 'Désactivé', 'Actif', 'Même capot fermé'
        traySub   = "Windows comme d’habitude", 'Statut toujours Disponible', 'Tourne capot fermé'

        statesTitle = 'Le clic gauche fait défiler trois statuts'
        statesDesc  = "1 Désactivé : Windows comme d’habitude. 2 Actif : la souris bouge de 0 pixel toutes les 60 secondes, votre statut reste Disponible et le PC éveillé. 3 Même capot fermé : fermer le capot ne fait rien et la veille passe sur Jamais ; les réglages d’origine sont sauvés avant. Un nouveau clic revient à Désactivé et remet les réglages."
        statesLines = @(@('Windows comme', "d’habitude."), @('Souris bougée de 0 pixel', 'toutes les 60 s : statut', 'Disponible, sans veille.'), @('Fermer le capot ne fait', 'rien, veille sur Jamais.', 'Réglages sauvés avant.'))
        statesBack  = 'Nouveau clic : retour à Désactivé, réglages remis'

        lidTitle   = 'Ce qui se passe quand on ferme le capot'
        lidDesc    = "Deux frises. Windows par défaut : capot fermé, le PC se met en veille, les tâches gèlent et le statut passe Absent. Troisième statut de Staying Alive : capot fermé, l’écran s’éteint mais le PC continue et les tâches avancent. Quitter le troisième statut remet les réglages d’origine."
        lidMark    = 'Capot fermé'
        lidRowA    = 'Windows par défaut'
        lidRowASub = 'capot fermé = veille'
        lidRowAText = 'Veille : tâches gelées, statut Absent.'
        lidRowB    = 'Staying Alive'
        lidRowBSub = 'statut 3'
        lidRowBText = 'Écran éteint : les tâches continuent.'
        lidFoot    = "En quittant le statut 3, les réglages d’origine du capot et de la veille reviennent."

        restTitle = "Comment vos réglages d’alimentation sont sauvés et remis"
        restDesc  = "1 Sauver : l’action du capot et le délai de veille, avec leur plan d’alimentation, sont écrits dans restore.json, qui n’est jamais écrasé. 2 Changer : le capot ne fait rien, la veille passe sur Jamais et une demande d’alimentation garde les tâches actives. Ensuite, l’une de trois choses arrive : vous quittez le troisième statut (un clic, ou batterie à 10 %), vous quittez l’outil ou la session se termine, ou l’outil plante ou le PC perd le courant. 3 Remettre : les valeurs sauvées retournent dans le plan sauvé, tout de suite ou au démarrage suivant après un plantage, et restore.json est supprimé."
        restSave  = 'Sauver les originaux'
        restSaveLines = 'Action du capot et délai de veille,', "avec leur plan d’alimentation, vont", 'dans restore.json, jamais écrasé.'
        restChange = 'Les changer'
        restChangeLines = 'Capot : ne rien faire. Veille : Jamais.', "Une demande d’alimentation garde", 'les tâches actives, écran éteint.'
        restEvents = @(@('Quitter le statut 3', 'un clic, ou batterie à 10 %'), @('Quitter ou fin de session', 'déconnexion ou arrêt du PC'), @('Plantage ou coupure', 'remis au démarrage suivant'))
        restRestore = 'Remettre'
        restRestoreLines = 'Les valeurs sauvées reviennent dans le plan sauvé, même si un autre plan est actif entre-temps.', 'Puis restore.json est supprimé.'
        restFoot = "Un restore.json abîmé est renommé restore.json.bad, un avertissement s’affiche et rien n’est écrit."
    }
}

function Get-TrayImage($s) {
    $out = @()
    for ($i = 0; $i -lt 3; $i++) {
        $x = $i * 244
        $out += Card $x 0 232 200 "c$i"
        $out += Text ($x + 16) 42 "d t$i" 34 ([string]($i + 1))
        $out += Icon ($i + 1) ($x + 80) 34 72
        $out += Text ($x + 116) 150 "d t$i" 26 $s.name[$i] 'middle'
        $out += Text ($x + 116) 176 "b t$i" 14 $s.traySub[$i] 'middle'
    }
    @{ W = 720; H = 200; Title = $s.trayTitle; Desc = $s.trayDesc; Body = $out }
}

function Get-StateDiagram($s) {
    $out = @()
    for ($i = 0; $i -lt 3; $i++) {
        $x = $i * 269
        $out += Card $x 0 221 200 "c$i"
        $out += Text ($x + 18) 60 "d t$i" 56 ([string]($i + 1))
        $out += Icon ($i + 1) ($x + 159) 18 44
        $out += Text ($x + 18) 104 "d t$i" 24 $s.name[$i]
        $y = 134
        foreach ($line in $s.statesLines[$i]) { $out += Text ($x + 18) $y "b t$i" 14.5 $line; $y += 21 }
        if ($i -lt 2) { $out += ArrowRight ($x + 227) ($x + 263) 100 }
    }
    $out += '<path d="M648.5,200 V238 H110.5 V216" class="ln"/>'
    $out += '<path d="M96.5,218 L110.5,202 L124.5,218 Z" class="ah"/>'
    $out += Text 380 284 'd t' 22 $s.statesBack 'middle'
    @{ W = 760; H = 294; Title = $s.statesTitle; Desc = $s.statesDesc; Body = $out }
}

function Get-LidDiagram($s) {
    $a = 110; $b = 238; $mark = 392
    $out = @()
    $out += Card $mark ($b - 66) 364 126 'c2'
    $out += Text $mark 24 'd t' 20 $s.lidMark 'middle'
    $out += "<path d=`"M$mark,34 V$($b + 60)`" class=`"mk`"/>"
    # Windows default: the pulse goes flat when the lid closes.
    $out += Text 0 ($a - 4) 'd t' 22 $s.lidRowA
    $out += Text 0 ($a + 20) 'b m' 14 $s.lidRowASub
    $out += "<path d=`"M190,$a $(Beat 222 $a) $(Beat 312 $a) H$mark`" class=`"pu`"/>"
    $out += "<path d=`"M$mark,$a H756`" class=`"fl`"/>"
    $out += Text 410 ($a + 42) 'b m' 14.5 $s.lidRowAText
    # Third state: it keeps beating behind the closed lid and lands on a check.
    $out += Icon 3 0 ($b - 44) 28
    $out += Text 36 ($b - 22) 'd t' 22 $s.lidRowB
    $out += Text 0 ($b + 6) 'b m' 14 $s.lidRowBSub
    $pulse = "M190,$b $(Beat 222 $b) $(Beat 312 $b) $(Beat 422 $b) $(Beat 522 $b) $(Beat 622 $b) H690 L704,$($b + 14) L736,$($b - 28)"
    $out += "<path d=`"$pulse`" class=`"pu`"/>"
    $out += Text 410 ($b + 44) 'b t2' 14.5 $s.lidRowBText
    $out += Text 0 ($b + 98) 'b m' 14.5 $s.lidFoot
    @{ W = 760; H = 346; Title = $s.lidTitle; Desc = $s.lidDesc; Body = $out }
}

function Get-RestoreDiagram($s) {
    $out = @()
    # 1 Save, 2 Change
    $out += Card 0 0 336 124 'c0'
    $out += Text 18 42 'd t0' 34 '1'
    $out += Text 46 40 'd t0' 24 $s.restSave
    $y = 70; foreach ($line in $s.restSaveLines) { $out += Text 18 $y 'b t0' 14 $line; $y += 21 }
    $out += ArrowRight 344 416 62
    $out += Card 420 0 340 124 'c2'
    $out += Text 438 42 'd t2' 34 '2'
    $out += Text 466 40 'd t2' 24 $s.restChange
    $y = 70; foreach ($line in $s.restChangeLines) { $out += Text 438 $y 'b t2' 14 $line; $y += 21 }
    # Then one of three events
    $out += '<path d="M590,124 V152 M114,152 H646" class="ln"/>'
    $centres = 118, 380, 642
    for ($i = 0; $i -lt 3; $i++) {
        $x = $i * 262
        $out += ArrowDown $centres[$i] 152 186
        $out += Card $x 186 236 68 'cc'
        $out += Text ($x + 16) 214 'd t' 20 $s.restEvents[$i][0]
        $out += Text ($x + 16) 239 'b m' 13.5 $s.restEvents[$i][1]
        $out += ArrowDown $centres[$i] 254 292
    }
    # 3 Restore
    $out += "<rect x=`"0`" y=`"292`" width=`"760`" height=`"104`" rx=`"6`" class=`"cg`"/>"
    $out += Text 18 334 'd tg' 34 '3'
    $out += Text 46 332 'd tg' 24 $s.restRestore
    $out += Text 18 362 'b tg' 14.5 $s.restRestoreLines[0]
    $out += Text 18 383 'b tg' 14.5 $s.restRestoreLines[1]
    $out += Text 0 426 'b m' 13.5 $s.restFoot
    @{ W = 760; H = 436; Title = $s.restTitle; Desc = $s.restDesc; Body = $out }
}

function ConvertTo-Svg($d, $theme) {
    $lines = @(
        "<svg xmlns=`"http://www.w3.org/2000/svg`" width=`"$($d.W)`" height=`"$($d.H)`" viewBox=`"0 0 $($d.W) $($d.H)`" role=`"img`" aria-labelledby=`"title desc`">"
        "<title id=`"title`">$(Esc $d.Title)</title>"
        "<desc id=`"desc`">$(Esc $d.Desc)</desc>"
        "<style>$(Get-Style $Themes[$theme])</style>"
    ) + $d.Body + '</svg>'
    ($lines -join "`n") + "`n"
}

if (-not (Test-Path -LiteralPath $OutDir)) { New-Item -ItemType Directory -Path $OutDir -Force | Out-Null }
$utf8 = New-Object Text.UTF8Encoding($false)
$builders = [ordered]@{
    'tray-states'     = 'Get-TrayImage'
    'diagram-states'  = 'Get-StateDiagram'
    'diagram-lid'     = 'Get-LidDiagram'
    'diagram-restore' = 'Get-RestoreDiagram'
}
foreach ($name in $builders.Keys) {
    foreach ($lang in 'en', 'fr') {
        $drawing = & $builders[$name] $Strings[$lang]
        foreach ($theme in $Themes.Keys) {
            $file = $name + $(if ($lang -eq 'fr') { '-fr' } else { '' }) + $(if ($theme -eq 'dark') { '-dark' } else { '' }) + '.svg'
            $path = Join-Path $OutDir $file
            [IO.File]::WriteAllText($path, (ConvertTo-Svg $drawing $theme), $utf8)
            Get-Item -LiteralPath $path
        }
    }
}
