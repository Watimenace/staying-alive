# Contributing to Staying Alive

Thanks for wanting to help. Staying Alive is a small tool, and I would like to keep it small, readable and safe. Bug reports, ideas and pull requests are all welcome.

By taking part you agree to follow the [Code of Conduct](CODE_OF_CONDUCT.md). For security problems, do not open a public issue: see [SECURITY.md](SECURITY.md).

## Run it locally

You need Windows and **Windows PowerShell 5.1** (the one built into Windows). Install the two dev modules for your user, no admin rights needed:

```powershell
Install-Module Pester -RequiredVersion 6.3.0 -Scope CurrentUser -Force -SkipPublisherCheck
Install-Module PSScriptAnalyzer -RequiredVersion 1.25.0 -Scope CurrentUser -Force -SkipPublisherCheck
```

Then, from the repository root:

```powershell
# Run the tests
Invoke-Pester -Path tests -CI

# Run the linter
Invoke-ScriptAnalyzer -Path . -Recurse -Settings ./PSScriptAnalyzerSettings.psd1 -EnableExit
```

Both must pass before you open a pull request. CI runs the same checks.

## Project rules

- **One readable script.** The tool lives in `StayingAlive.ps1`. Prefer clear code over clever code.
- **No admin rights.** Everything must work for a standard user.
- **Never leave power settings changed.** Whatever the tool changes, it must restore: when leaving a state, on quit, at session end, and after a crash.
- **Encoding.** Save every `.ps1`, `.psm1` and `.psd1` file as **UTF-8 with BOM** and **CRLF** line endings. Windows PowerShell 5.1 reads files without a BOM as ANSI, which silently corrupts accents and other non-ASCII characters.
- **Two languages.** All user-facing text exists in English and French. Keep both in sync.
- **Tooltips are at most 63 characters** (a Windows tray tooltip limit).

## Commit messages

Start with a conventional prefix: `feat`, `fix`, `docs`, `ci`, `chore`, `test` or `refactor`.

```text
fix: restore the lid action after a crash
docs: explain the battery guard
```

## Pull requests

Keep them focused, fill in the template, and add a line under **Unreleased** in `CHANGELOG.md`. If behaviour changes, update the docs in English and French (`README.md`, `README.fr.md` and the `docs/` site).

## Releases

Only the maintainer releases. The maintainer tags `vX.Y.Z`; the release workflow runs the tests, builds the zip, the installer and the SHA256 checksums, attests their build provenance, and publishes the release.
