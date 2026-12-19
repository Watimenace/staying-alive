[English](README.md) · **Français**

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/img/logo-dark.svg">
    <img src="docs/assets/img/logo.svg" alt="Staying Alive" width="360">
  </picture>
</p>

<p align="center">
  <strong>Une petite icône qui garde votre PC Windows actif pour les programmes dont vous avez besoin.</strong><br>
  Pas d'inactivité, pas de mise en veille, et les longues tâches continuent, même capot fermé.
</p>

<p align="center">
  <a href="https://github.com/watimenace/staying-alive/releases/latest"><img alt="Dernière version" src="https://img.shields.io/github/v/release/watimenace/staying-alive?label=version"></a>
  <a href="https://github.com/watimenace/staying-alive/actions/workflows/ci.yml"><img alt="CI" src="https://github.com/watimenace/staying-alive/actions/workflows/ci.yml/badge.svg"></a>
  <a href="LICENSE"><img alt="Licence MIT" src="https://img.shields.io/github/license/watimenace/staying-alive?label=licence"></a>
  <img alt="Windows 10/11 · PowerShell 5.1" src="https://img.shields.io/badge/Windows_10%2F11-PowerShell_5.1-0b2a4a">
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/img/tray-states-fr-dark.svg">
    <img src="docs/assets/img/tray-states-fr.svg" alt="Les trois icônes : un anneau gris pour Désactivé, un validé vert pour Actif, un validé vert dans un anneau doré pour Actif, même capot fermé." width="720">
  </picture>
</p>

## Pourquoi

Deux agacements quotidiens sur un portable Windows :

- **Windows vous croit inactif au bout de quelques minutes**, alors que vous lisez, réfléchissez ou êtes au téléphone : l'écran s'assombrit, le PC se met en veille, et les programmes qui suivent votre activité vous considèrent comme absent (Teams, par exemple, vous passe « Absent »).
- **Vous fermez le capot et tout s'arrête** : la compilation, le téléchargement, l'agent de code IA qui avait encore vingt minutes de travail.

Staying Alive règle les deux en un clic, et remet vos réglages quand vous avez fini.

## Fonctionnalités

- **Trois statuts, un clic.** Le clic gauche fait défiler Désactivé → Actif → Actif, même capot fermé. Le clic droit ouvre un menu.
- **Le PC reste actif.** En mode Actif, un mouvement de souris de zéro pixel toutes les 60 secondes remet à zéro le compteur d'inactivité de Windows : vos programmes favoris voient un PC actif (Teams, par exemple, vous affiche toujours « Disponible »). Le curseur ne bouge jamais.
- **Le travail continue capot fermé.** Dans le troisième statut, fermer le capot ne fait rien, la mise en veille passe à « Jamais », et une demande d'alimentation « système requis » garde les tâches en marche écran éteint, même session verrouillée.
- **Vos réglages reviennent.** Les valeurs d'origine du capot et de la veille sont enregistrées d'abord, puis remises quand vous quittez le troisième statut, quittez l'outil, fermez la session ou éteignez, et au lancement suivant après un plantage.
- **Prudent par défaut.** Les stratégies d'entreprise sont détectées (le troisième statut est alors désactivé), et le troisième statut se coupe tout seul à 10 % de batterie.
- **Léger et lisible.** Un seul script PowerShell, sans droits administrateur, sans service, rien n'est envoyé sur le réseau. Interface en français et en anglais.

## Installation

Windows 10 (1809 ou plus récent) ou Windows 11, avec Windows PowerShell 5.1 intégré. Sans droits administrateur.

**Avec le zip (recommandé)**

1. Téléchargez [`StayingAlive.zip`](https://github.com/watimenace/staying-alive/releases/latest/download/StayingAlive.zip) depuis la dernière version.
2. Décompressez-le et double-cliquez sur **`install.cmd`**.

L'outil est copié dans `%LOCALAPPDATA%\Programs\StayingAlive`, reçoit un raccourci dans le menu Démarrer, se lance avec Windows et apparaît dans **Paramètres > Applications > Applications installées**.

**En une ligne (PowerShell)**

```powershell
irm https://github.com/watimenace/staying-alive/releases/latest/download/install.ps1 | iex
```

L'installeur télécharge le zip de la même version et le compare au `SHA256SUMS.txt` de la version avant d'installer quoi que ce soit : un téléchargement abîmé ou incomplet s'arrête là. Les versions sont immuables, et l'attestation ci-dessous prouve où le zip a été construit. Si vous préférez le lire d'abord (une bonne habitude avec toute commande en une ligne) :

```powershell
irm https://github.com/watimenace/staying-alive/releases/latest/download/install.ps1 -OutFile install.ps1
notepad install.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1
```

Chaque version porte aussi une [attestation de provenance](https://docs.github.com/actions/security-for-github-actions/using-artifact-attestations) : `gh attestation verify StayingAlive.zip -R watimenace/staying-alive` prouve que le zip a été construit à partir de ce dépôt par son workflow de publication.

## Utilisation

| Icône | Statut | Effet |
|:---:|---|---|
| <img src="docs/assets/img/state-1.svg" width="20" alt=""> | **Désactivé** | Rien. Windows se comporte comme d'habitude. |
| <img src="docs/assets/img/state-2.svg" width="20" alt=""> | **Actif** | Remet le compteur d'inactivité à zéro toutes les 60 s : le PC reste actif pour vos programmes et ne se met pas en veille par inactivité tant que la session est ouverte. |
| <img src="docs/assets/img/state-3.svg" width="20" alt=""> | **Actif, même capot fermé** | Comme Actif, et en plus : fermer le capot ne fait rien, la veille passe à « Jamais » et les longues tâches continuent écran éteint, session verrouillée ou non. |

Staying Alive démarre toujours en **Désactivé**. Le quitter depuis le menu remet tout en place.

## Comment ça marche

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/img/diagram-states-fr-dark.svg">
  <img src="docs/assets/img/diagram-states-fr.svg" alt="Le clic gauche fait défiler Désactivé, Actif et Actif même capot fermé, puis revient à Désactivé." width="760">
</picture>

**Fermer le capot.** Par défaut, Windows se met en veille : les tâches se figent jusqu'à la réouverture. Dans le troisième statut, l'écran s'éteint mais le PC continue de tourner.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/img/diagram-lid-fr-dark.svg">
  <img src="docs/assets/img/diagram-lid-fr.svg" alt="Frise. Windows par défaut : capot fermé, le PC se met en veille et les tâches s'arrêtent. Troisième statut : capot fermé, écran éteint, les tâches continuent, les réglages sont remis ensuite." width="760">
</picture>

**Les réglages sont toujours remis.** Avant toute modification, Staying Alive écrit les valeurs d'origine et le mode d'alimentation auquel elles appartiennent dans `%LOCALAPPDATA%\StayingAlive\restore.json`. Ce fichier n'est jamais écrasé : un plantage ne peut pas faire perdre les valeurs d'origine.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/img/diagram-restore-fr-dark.svg">
  <img src="docs/assets/img/diagram-restore-fr.svg" alt="Enregistrer les valeurs d'origine, puis les modifier, puis les remettre en quittant le troisième statut, en quittant l'outil ou en fin de session. Après un plantage, le lancement suivant les remet." width="760">
</picture>

Sous le capot, uniquement des API Windows documentées : `mouse_event` pour le mouvement de zéro pixel, `PowerWriteACValueIndex` / `PowerWriteDCValueIndex` pour l'action du capot et le délai de veille du mode d'alimentation actif, et `PowerSetRequest` pour la demande « système requis ».

## Questions fréquentes

<details>
<summary><strong>Est-ce que ça permet de rester actif sur Teams, Slack et les autres applications qui suivent votre activité ?</strong></summary>

Oui, tant que la session est ouverte. Ces applications se fient au compteur d'inactivité de Windows (Teams, par exemple, vous passe « Absent » après cinq minutes sans clavier ni souris), et le mouvement de zéro pixel remet ce compteur à zéro chaque minute. Staying Alive ne touche pas aux applications elles-mêmes.
</details>

<details>
<summary><strong>Pourquoi suis-je « Absent » quand mon PC est verrouillé ?</strong></summary>

Les messageries considèrent une session verrouillée comme absente, quoi qu'il arrive. Staying Alive ne peut pas changer cela et n'essaie pas. Le troisième statut garde le PC en marche une fois verrouillé ; il ne vous fait pas paraître présent.
</details>

<details>
<summary><strong>Est-ce autorisé au travail ?</strong></summary>

Cela dépend de votre employeur. Certaines entreprises interdisent les outils qui gardent un ordinateur actif. Vérifiez les règles de la vôtre. Staying Alive ne cache pas ce qu'il fait : il est visible dans la zone de notification et listé dans les applications installées.
</details>

<details>
<summary><strong>Mon organisation gère les réglages d'alimentation. Que se passe-t-il ?</strong></summary>

Si une stratégie de groupe ou un réglage MDM impose l'action du capot ou le délai de veille, le troisième statut est grisé dans le menu (« géré par votre organisation ») et le clic gauche alterne seulement entre Désactivé et Actif.
</details>

<details>
<summary><strong>Chaleur et batterie ?</strong></summary>

Un portable fermé qui travaille chauffe quand même. Ne le rangez pas dans un sac en troisième statut ; Staying Alive vous le rappelle la première fois que vous l'activez après chaque démarrage. Sur batterie, le troisième statut se coupe tout seul à 10 % et vos réglages sont remis.
</details>

<details>
<summary><strong>Pourquoi <code>-ExecutionPolicy Bypass</code> et <code>conhost --headless</code> ?</strong></summary>

Par défaut, Windows n'exécute aucun script PowerShell. `-ExecutionPolicy Bypass` ne vaut que pour ce processus PowerShell ; aucun réglage système n'est modifié. `conhost.exe --headless` lance PowerShell sans faire clignoter de fenêtre de console. Certains outils de sécurité d'entreprise signalent ce schéma ; voir la question suivante.
</details>

<details>
<summary><strong>Mon antivirus se plaint.</strong></summary>

Un script qui bouge la souris, change des réglages d'alimentation et tourne caché peut paraître suspect à une analyse heuristique. Tout l'outil tient dans un seul fichier lisible, `StayingAlive.ps1`. Chaque version est construite par GitHub Actions avec une attestation de provenance et un SHA256 publié. Si l'outil de sécurité de votre entreprise le bloque, parlez-en à votre service informatique plutôt que de le contourner.
</details>

<details>
<summary><strong>Et s'il plante, ou si le PC perd l'alimentation, en troisième statut ?</strong></summary>

Les valeurs d'origine restent dans `%LOCALAPPDATA%\StayingAlive\restore.json` et sont remises au lancement suivant. Vous pouvez aussi les remettre tout de suite :

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:LOCALAPPDATA\Programs\StayingAlive\StayingAlive.ps1" -Restore
```

Si le fichier est abîmé, il est renommé `restore.json.bad` et un avertissement s'affiche. Réglez alors à nouveau le capot et la veille dans **Paramètres > Système > Alimentation et batterie**, ou avec `powercfg` (ce sont les valeurs par défaut de Windows, à ajuster à votre goût) :

```powershell
powercfg /setacvalueindex SCHEME_CURRENT SUB_BUTTONS LIDACTION 1
powercfg /setdcvalueindex SCHEME_CURRENT SUB_BUTTONS LIDACTION 1
powercfg /setacvalueindex SCHEME_CURRENT SUB_SLEEP STANDBYIDLE 1800
powercfg /setdcvalueindex SCHEME_CURRENT SUB_SLEEP STANDBYIDLE 900
powercfg /setactive SCHEME_CURRENT
```
</details>

<details>
<summary><strong>Comment garder l'icône visible sous Windows 11 ?</strong></summary>

Faites-la glisser du menu de débordement (la flèche `^`) vers la barre des tâches. Ou ouvrez **Paramètres > Personnalisation > Barre des tâches > Autres icônes de la barre d'état système** et activez l'entrée **Windows PowerShell** : Staying Alive tourne à l'intérieur.
</details>

<details>
<summary><strong>Comment vérifier que le troisième statut est actif ?</strong></summary>

Dans un terminal ouvert en administrateur, lancez `powercfg /requests`. Tant que le troisième statut est actif, `Staying Alive: lid-closed mode` apparaît sous `SYSTEM`.
</details>

## Comparaison avec d'autres outils

| | Remet à zéro l'inactivité | Tourne capot fermé | Remet vos réglages | Sans admin ni installeur | Open source |
|---|:---:|:---:|:---:|:---:|:---:|
| **Staying Alive** | ✅ | ✅ | ✅ | ✅ | ✅ MIT |
| PowerToys Awake | ❌ empêche seulement la veille | ❌ | rien à remettre | ❌ fait partie de PowerToys | ✅ MIT |
| Agitateurs de souris | ✅ | ❌ | rien à remettre | ✅ | certains |
| Utilitaires de capot (NoSleep, LidAwake…) | ❌ | ✅ | variable | variable | ✅ |
| Changer le réglage du capot à la main | ❌ | ✅ | à vous d'y penser | ✅ | — |

Chacun de ces outils fait bien ce pour quoi il a été conçu. Staying Alive réunit les deux usages en un clic et ne laisse rien derrière lui. Si ce tableau se trompe sur un outil, ouvrez une issue.

## Désinstallation

**Paramètres > Applications > Applications installées > Staying Alive > Désinstaller**, ou lancez `uninstall.cmd` depuis le zip. Les deux arrêtent l'outil, remettent vos réglages d'alimentation, et suppriment les raccourcis, le dossier du programme et `%LOCALAPPDATA%\StayingAlive`.

## Testé sur

Windows 11 avec veille moderne (S0), Windows PowerShell 5.1, y compris le troisième statut capot fermé, session verrouillée et sur batterie. Les API utilisées existent depuis Windows 10 1809, et le troisième statut devrait fonctionner sur les portables à veille classique S3, mais ces cas ne sont pas encore testés. Vos retours sont les bienvenus.

## Contribuer

Signalements de bugs, idées et pull requests sont les bienvenus. Voir [CONTRIBUTING.md](CONTRIBUTING.md) (en anglais). Merci de signaler les failles de sécurité en privé, comme expliqué dans [SECURITY.md](SECURITY.md).

## Licence

[MIT](LICENSE) © 2026 Watimenace
