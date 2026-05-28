# Infisical Secret Scan Demo

Two end-to-end scenarios run against this repo:

- **Scenario A — default rules only.** Catches well-known patterns. Misses anything custom. May flood you with false positives from docs/examples.
- **Scenario B — custom `.infisical-scan.toml`.** Adds rules for company-internal token formats and allowlists the noise.

The point of the demo is to make the **gap** between A and B visible.

---

## Prerequisites

Install the Infisical CLI ([docs](https://infisical.com/docs/cli/overview)):

```bash
# macOS
brew install infisical/get-cli/infisical

# Linux
curl -1sLf 'https://dl.cloudsmith.io/public/infisical/infisical-cli/setup.deb.sh' | sudo -E bash
sudo apt-get update && sudo apt-get install -y infisical

# verify
infisical --version
infisical scan --help
```

You do **not** need to log into Infisical to run `infisical scan` — it runs purely locally against git history.

---

## Repo state for the demo

Four commits:

```
51c4055  feat: integrate Acme partner billing API          <-- custom-format token
35c9485  security: remove .env and hardcoded creds          <-- the "fix" (working tree clean)
f23f111  Add env config and deploy script                   <-- the "oops"
c93b1f1  Initial commit: scaffold billing-api
```

The interesting secrets across all commits:

| Type | Example | Where | Default rule catches? |
|---|---|---|---|
| AWS Access Key ID | `AKIAIOSFODNN7EXAMPLE` | `.env`, `deploy.sh` (in history) | Yes |
| AWS Secret Access Key | `wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY` | `.env` (in history) | Yes |
| Stripe live key | `sk_live_…` | `.env`, `docker-compose.yml` (in history) | Yes |
| GitHub PAT | `ghp_…` | `.env` (in history) | Yes |
| SendGrid | `SG.…` | `.env` (in history) | Yes |
| JWT secret (hex) | 64-char hex | `.env` (in history) | Sometimes (entropy rule) |
| Infisical token | `st.<uuid>.<hex>.<hex>` | `.env`, `deploy.sh` (in history) | Depends on ruleset version |
| **Acme PAT** | `acme_pat_live_<32 hex>` | `src/integrations/acme.js` (current) | **No — unknown prefix** |
| **Acme webhook** | `acme_whsec_<40 hex>` | `src/integrations/acme.js` (current) | **No — unknown prefix** |

---

## Scenario A — scan with default rules only

Run from the repo root. Temporarily move the config aside so the default rules apply:

```bash
mv .infisical-scan.toml .infisical-scan.toml.bak 2>/dev/null

# Scan git history (all commits, all blobs)
infisical scan --verbose

# Scan only the working tree (no git history)
infisical scan --no-git --verbose
```

### What to expect

`infisical scan` (git mode) walks every commit and prints a finding per match:

```
Finding:      AWS Access Key ID
Secret:       AKIAIOSFODNN7EXAMPLE
RuleID:       aws-access-token
Entropy:      3.65
File:         .env
Line:         6
Commit:       f23f111…
Author:       Alex Dev
Email:        alex@example.com
Date:         …
Fingerprint:  f23f111…:.env:aws-access-token:6
─────────────────────────────────────────
Finding:      Stripe API Key
…
```

Two problems show up:

1. **False positives.** `AKIAIOSFODNN7EXAMPLE` is AWS's own documentation example — flagged anyway. `.env.example` placeholders also surface depending on what you put in them.
2. **False negatives.** Neither `acme_pat_live_…` nor `acme_whsec_…` in `src/integrations/acme.js` are reported. The default ruleset has no idea Acme tokens exist.

`infisical scan --no-git` will report **zero** findings for the historical leaks (the working tree was "cleaned" in commit `35c9485`) but will catch the Acme tokens since they're in the current working tree. This is exactly the asymmetry that makes scanning history non-optional.

---

## Scenario B — scan with custom `.infisical-scan.toml`

Restore the config:

```bash
mv .infisical-scan.toml.bak .infisical-scan.toml 2>/dev/null
cat .infisical-scan.toml
```

The config does three things:

1. `useDefault = true` — keeps every default rule.
2. Adds three custom rules: `acme-personal-access-token`, `acme-webhook-secret`, `infisical-machine-identity-token`.
3. Adds a global `[allowlist]` that suppresses AWS docs example values and skips `.env.example` and `node_modules/`.

Run the same scan:

```bash
infisical scan --config .infisical-scan.toml --verbose
```

### What changes

- **New findings** for the Acme tokens in `src/integrations/acme.js` (rules `acme-personal-access-token`, `acme-webhook-secret`).
- **The Infisical machine-identity token** in `.env` / `deploy.sh` is now caught even if the default rule didn't recognize the dotted-segment format.
- **The AWS docs example values stop appearing** in output — allowlist regex matched them.
- **`.env.example` is skipped entirely** — allowlist path matched it.

You should see roughly: more genuine findings, fewer false positives, same scan time.

---

## Side-by-side mental model

| Without config | With config |
|---|---|
| Catches: industry-standard token shapes (AWS, Stripe, GitHub, SendGrid). | Same, plus every custom internal format you declare. |
| Misses: anything proprietary (`acme_pat_`, `acme_whsec_`, internal HMAC names). | Catches custom formats by regex + keyword. |
| Flags AWS docs example as a real key. | Allowlist suppresses it. |
| Flags every placeholder in `.env.example`. | Path allowlist suppresses the whole file. |
| Same finding repeats across commits — noisy review. | Use `fingerprint` ignore file or finer allowlist to dedupe. |

---

## CI integration sketch

To fail the build on any finding:

```yaml
# .github/workflows/secret-scan.yml
name: secret-scan
on: [push, pull_request]
jobs:
  scan:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with: { fetch-depth: 0 }   # IMPORTANT: full history, not shallow
      - run: |
          curl -1sLf 'https://dl.cloudsmith.io/public/infisical/infisical-cli/setup.deb.sh' | sudo -E bash
          sudo apt-get install -y infisical
      - run: infisical scan --config .infisical-scan.toml --redact
```

Notes:

- `fetch-depth: 0` matters — a shallow clone hides historical commits, exactly where leaked secrets hide.
- `--redact` masks the matched secret in the CI log so the scanner output itself doesn't become a second leak.
- For PR-only scans (faster, less noise on already-merged history): `infisical scan --log-opts="origin/main..HEAD"`.

---

## Writing your own rules — quick reference

Each rule lives in `[[rules]]`:

```toml
[[rules]]
id          = "your-rule-id"           # unique, kebab-case
description = "Human-readable name"     # shown in findings
regex       = '''your_prefix_[A-Za-z0-9]{32}'''
keywords    = ["your_prefix_"]          # pre-filter; speeds up scan dramatically
entropy     = 3.5                       # optional: minimum Shannon entropy of the match
tags        = ["team-x", "api-key"]    # optional metadata
```

- **Always include `keywords`** when your token has a fixed prefix. The engine skips files that don't contain any keyword, which is what keeps `infisical scan` fast on large repos.
- **Tighten regex over time.** `[A-Za-z0-9]{32,64}` is fine to start, but if you know the exact length and charset, encode it — fewer false positives.
- **Test with `--no-git` first** on a fixture file before turning a new rule loose on history.

---

## Cleanup after the demo

The config file and this doc are untracked (`git status` will show them). To reset the simulated repo to its three- or four-commit timeline, simply leave the working tree alone — none of the demo artifacts are in git history.
