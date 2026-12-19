# Security policy

## Supported versions

Only the latest release is supported. Please update to it before reporting.

## Reporting a vulnerability

Please report privately, not in a public issue.

1. Open the repository's **Security** tab.
2. Choose **Report a vulnerability** (private vulnerability reporting), or go directly to <https://github.com/watimenace/staying-alive/security/advisories/new>.

Please include:

- the Staying Alive version, Windows version and PowerShell version;
- what you found and why it matters;
- steps to reproduce, or a proof of concept;
- any suggested fix.

This is a hobby project maintained on a best-effort basis: I will try to answer and fix reasonably quickly, but I cannot promise a timeline. There is no bug bounty.

## Scope notes

- The tool changes two settings of the active power plan (lid action, sleep timeout), which apply to the whole PC and every account on it, holds a "system required" power request while it runs, and restores the original values afterwards.
- It makes no network access at runtime.
- The installer downloads only from this repository's releases and checks the zip against the release's `SHA256SUMS.txt`. Releases are immutable and carry a build provenance attestation.
