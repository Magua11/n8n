# Test Coverage Analysis

## Current State

This repository has **zero automated tests**. It is a deployment/infrastructure repository containing:

| File | Purpose |
|------|---------|
| `docker-compose.yml` | n8n + PostgreSQL service definitions |
| `scripts/deploy.sh` | Deployment automation (pull, backup, restart) |
| `scripts/generate-env.sh` | Secure `.env` file generation |
| `.github/workflows/deploy.yml` | CI/CD trigger (push to main → deploy) |

---

## Proposed Test Areas

### 1. Shell Script Unit Tests — `scripts/deploy.sh`

**Tool:** [BATS (Bash Automated Testing System)](https://github.com/bats-core/bats-core)

The deployment script has several distinct logical paths that are untested and involve production risk:

#### a) `.env` existence check
```
if [ ! -f "$STACK_DIR/.env" ]; then ... exit 1; fi
```
- Test: exits with code 1 and prints a helpful error when `.env` is missing.
- Test: continues successfully when `.env` exists.

#### b) `--no-pull` flag handling
- Test: skips `git pull` when `--no-pull` is passed.
- Test: skips `git pull` when current branch is not `main`.
- Test: runs `git pull` on `main` without `--no-pull`.

#### c) Database backup logic
```
if docker ps --format '{{.Names}}' | grep -q '^n8n-db$'; then ...
```
- Test: creates a timestamped `.sql` backup file when the container is running.
- Test: skips silently when the container is not running.
- Test: retains only the 10 most recent backups (prunes older ones).

#### d) `docker compose` lifecycle
- Test: calls `docker compose down` before pulling images.
- Test: calls `docker compose pull` then `docker compose up -d`.

**Suggested file:** `tests/deploy.bats`

---

### 2. Shell Script Unit Tests — `scripts/generate-env.sh`

#### a) Overwrite guard
- Test: aborts without modifying the file if user answers `N` when `.env` exists.
- Test: creates a `.bak.*` backup before overwriting when user answers `Y`.

#### b) Secret generation
- Test: `POSTGRES_PASSWORD` is exactly 24 characters and alphanumeric.
- Test: `N8N_ENCRYPTION_KEY` is exactly 64 hex characters.
- Test: the generated `.env` file has permissions `600` (not world-readable).

#### c) Output correctness
- Test: `.env` contains all required keys (`POSTGRES_DB`, `POSTGRES_USER`, `POSTGRES_PASSWORD`, `N8N_ENCRYPTION_KEY`, `GENERIC_TIMEZONE`, `N8N_PROTOCOL`, `WEBHOOK_URL`, `N8N_HOST`).
- Test: timezone, protocol, and webhook URL defaults apply correctly when the user presses Enter.

**Suggested file:** `tests/generate-env.bats`

---

### 3. Docker Compose Validation

**Tool:** `docker compose config` (built-in, no extra dependencies)

The compose file is never validated in CI. A syntax or interpolation error in `docker-compose.yml` would only be caught at deploy time — in production.

- Test: `docker compose config` exits 0 (validates YAML structure and schema).
- Test: all required environment variables are documented in `.env.example`.
- Test: no required variable is missing from `.env.example` (diff between `env_file` references and example keys).

**Suggested file:** `tests/compose.bats` or a dedicated CI step.

---

### 4. CI/CD Workflow Improvements — `.github/workflows/deploy.yml`

The current workflow is minimal (one step, no validation):

```yaml
steps:
  - name: Deploy n8n
    run: ${{ vars.STACK_ROOT }}/n8n/scripts/deploy.sh
```

#### Proposed additions:
- **Pre-deploy validation step**: run `docker compose config` before deploying.
- **Shell script linting**: add `shellcheck` on both scripts as a separate CI job that runs on every PR (not just pushes to `main`).
- **Post-deploy health check**: poll `GET /healthz` after deploy and fail the workflow if n8n doesn't become healthy within a timeout.

---

### 5. `.env.example` Completeness Check

`.env.example` documents the environment variables, but there is no automated check that it stays in sync with what `docker-compose.yml` actually uses.

- Test: every `${VAR}` reference in `docker-compose.yml` has a corresponding entry in `.env.example`.

This prevents silent misconfiguration where a new variable is added to the compose file but not documented.

---

## Priority Order

| Priority | Area | Effort | Risk Mitigated |
|----------|------|--------|----------------|
| High | `deploy.sh` backup rotation test | Low | Data loss from incorrect pruning |
| High | `deploy.sh` `.env` guard test | Low | Failed deploy with no error signal |
| High | `docker compose config` in CI | Very Low | Broken deploy from YAML error |
| Medium | `generate-env.sh` file permission test | Low | Secret exposure via wrong permissions |
| Medium | `generate-env.sh` key length/format test | Low | Weak/malformed secrets in production |
| Medium | `shellcheck` linting in CI | Very Low | Script bugs caught before deploy |
| Low | Post-deploy health check in CI | Medium | Silent deploy failures |
| Low | `.env.example` completeness check | Low | Undocumented required variables |

---

## Suggested Repository Structure

```
n8n/
├── tests/
│   ├── deploy.bats          # Tests for scripts/deploy.sh
│   ├── generate-env.bats    # Tests for scripts/generate-env.sh
│   └── compose.bats         # Docker Compose validation
├── .github/
│   └── workflows/
│       ├── deploy.yml        # Deploy on push to main (existing)
│       └── test.yml          # NEW: lint + test on every PR
└── ...
```
