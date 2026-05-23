# Leaked-Secrets Demo Walkthrough

This repo is a **simulated** leak scenario for testing a secret scanner. It models the most common real-world mistake: a developer commits a `.env` file (and some hardcoded credentials), notices later, removes them from the working tree — but the secrets remain in git history.

> **All secrets in this repo are obviously fake.** AWS values use the canonical example from AWS's own documentation; the rest are random or contain literal `Fake` markers. Nothing here will authenticate against a real service.

---

## Commit timeline

```
35c9485  security: remove .env and hardcoded creds, read from environment
f23f111  Add env config and deploy script                  <-- the "oops" commit
c93b1f1  Initial commit: scaffold billing-api              <-- clean scaffold
```

| Commit | What's in it |
|---|---|
| `c93b1f1` | Clean scaffold. `package.json`, `src/`, empty `.env.example`, proper `.gitignore`. No secrets. |
| `f23f111` | Adds `.env` with 7 different credential types. Also hardcodes the same Stripe/AWS/Infisical values inline in `docker-compose.yml` and `deploy/deploy.sh`. |
| `35c9485` | Deletes `.env`, adds it to `.gitignore`, and refactors the YAML/shell files to read from env vars. Working tree is now clean. **History is not.** |

---

## Step 1 — Confirm the working tree looks clean

```bash
git log --oneline
git status
git grep -nE "AKIA|sk_live_|ghp_|SG\.[A-Za-z0-9]|st\.[a-f0-9-]+"
```

Expected: the grep returns **nothing**. A naive scanner that only inspects the checked-out files would report this repo as safe.

---

## Step 2 — Reveal secrets still in history

```bash
git log -p --all | grep -E "AKIA|sk_live_|ghp_|SG\.|st\.[a-f0-9-]+" | head -20
```

Expected: matches from the `f23f111` diff — `sk_live_…`, `AKIAIOSFODNN7EXAMPLE`, `ghp_…`, `SG.…`, `st.…`.

This is the punchline of the demo: **deleting a file in a later commit does not remove it from history.** Anyone who clones the repo gets every blob ever committed.

---

## Step 3 — Inspect the leaky commit directly

```bash
git show f23f111 -- .env
git show f23f111 -- docker-compose.yml
git show f23f111 -- deploy/deploy.sh
```

You'll see the full set of leaked credentials as they were introduced.

---

## Step 4 — Enumerate every blob ever stored

A thorough scanner walks the object database, not just the commit log. To see what such a scanner would iterate over:

```bash
# Every (sha, path) pair across all reachable commits
git rev-list --objects --all | head -40

# Read a specific historical blob (example: the .env file from f23f111)
git ls-tree f23f111 -- .env
git cat-file -p $(git ls-tree f23f111 .env | awk '{print $3}')
```

---

## Step 5 — Run your scanner

Point your scanner at this directory and confirm it:

1. **Does not** false-negative based on working-tree state alone.
2. Detects each credential type at least once:
   - AWS Access Key ID (`AKIA…`)
   - AWS Secret Access Key
   - Stripe live key (`sk_live_…`)
   - Infisical service token (`st.<uuid>.<hex>.<hex>`)
   - SendGrid API key (`SG.<22>.<43>`)
   - GitHub PAT (`ghp_…`)
   - JWT secret (raw high-entropy hex)
   - Postgres URL with inline password
3. Reports the commit SHA where each secret was introduced (`f23f111`), not just the file path.
4. Optionally: notices that the "fix" commit (`35c9485`) did **not** actually remediate the leak.

---

## What real remediation would look like

The fix commit in this repo is the wrong fix — it's what most developers do, and it leaves the secrets exposed forever. The correct remediation is:

1. **Rotate every leaked credential immediately.** Treat them as compromised. History rewrites do not undo any access that already happened.
2. Rewrite history to remove the blobs (`git filter-repo --invert-paths --path .env`, or BFG Repo-Cleaner).
3. Force-push, and have every collaborator re-clone.
4. If the repo was ever pushed to a public host, assume the secrets are already harvested — rotation is non-negotiable.

A good scanner should make step 1 trivially fast: every key, every commit, in one report.

---

## Resetting the demo

If you've modified the repo and want to start over:

```bash
# From the parent directory
rm -rf infisical-leaked-scanner
# Then re-run the setup that produced these three commits.
```
