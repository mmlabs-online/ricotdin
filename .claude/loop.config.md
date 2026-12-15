# Loop config — Ricotdin

Project-specific settings for the spaceM project-kit commands (`/run`, `/ticket`, `/bug`, `/solo`, `/status`)
and the `planner` / `implementer` / `reviewer` agents. Written by `/apply-kit`, then owned by this project:
a kit upgrade never overwrites this file. Keep it short; rules themselves live in `CLAUDE.md`.

## Identity
- Ticket prefix: `RCD` (tickets `RCD-001`…; bugs `BUG-036`…).
- Bug IDs continue the numbering of `ai-instruction/bugs.md` (BUG-001…BUG-035 used there): the next bug is the
  highest `BUG-xxx` in `ai-instruction/bugs.md` **and** `work/tickets/` + 1. Never reuse a number.
- Ticket IDs: a ticket for a feature row in `ai-instruction/tracking.md` reuses that feature code (`REC-06`,
  `ADM-08`; `REC-06.n` for a split); `RCD-NNN` for everything else.
- Owner: Ming. Reports to Ming in Vietnamese. Ming merges every PR; agents never approve, merge or enable auto-merge.

## Selection
<!-- board: first runnable row in work/backlog.md order (row order is run order).
     priority: P0 > P1 > P2 > P3, then board order. -->
- Pick order: `board`

## Scope sources
<!-- Files the planner quotes. Order = precedence. -->
- `CLAUDE.md` and the `docs/architecture/*.md` file its §0.x table names for the area (binding rules)
- `ai-instruction/tracking.md` (feature progress) and `ai-instruction/features/feature-*.md` (specs)
- `ai-instruction/bugs.md`
- `ai-instruction/roadmap.md`
- `docs/product-features.md`, `docs/product-brief.md`
- `work/decisions.md`

## Prepare
<!-- Run by /run step 0 so checks can run (install, local DB…). "None" if nothing. -->
- `cd app/api && uv sync --locked` (ffmpeg must be installed for the api tests)
- `cd app/web && npm ci`

## Checks
<!-- Every one must pass before a PASS. Omit a row that does not exist. -->
| Check | Command |
|---|---|
| api format | `cd app/api && uv run ruff format --check .` |
| api lint / typecheck | `cd app/api && uv run ruff check . && uv run mypy` |
| api test | `cd app/api && uv run pytest -q` |
| web lint / typecheck | `cd app/web && npm run typecheck && npm run lint` |
| web test | `cd app/web && npm test` |
| web build | `cd app/web && npm run build` |

Run only the api rows when the diff touches only `app/api/**`, only the web rows for only `app/web/**` (CI is
path-filtered the same way). `npm run e2e` runs in CI (`ci-web.yml`); run it locally only for flow changes.

Bug test level: pytest unit test in `app/api/tests/test_<topic>.py` (no network/DB; DB only in
`test_*_integration.py` against a container, never the shared server) / Vitest `app/web/src/**/<name>.test.ts(x)`; when it cannot see the bug, a one-off scripted check recorded in impl-log.

## Plan approval gate
<!-- high-paths: only tickets touching a High path (TuDoCuaTui default).
     high-paths+P1: also every P1 ticket (spaceM CLAUDE.md §8). -->
- Policy: `high-paths`

## High paths
<!-- Mirror of `high:` in .github/risk-tiers.yml. Money, secrets, prod deploy config, mail sending, DB migrations. -->
- `.github/risk-tiers.yml`
- `app/api/migrations/**`, `app/api/alembic.ini` (DB migrations; `0001_baseline.sql` is frozen)
- `app/api/app/auth/**`, `app/api/app/db/**` (sign-in, DB roles, RLS request context)
- `app/api/app/services/crypto.py`, `app/api/app/services/keys/**`, `app/api/app/core/settings.py` (secrets handling)
- `**/Dockerfile*`, `app/api/deploy/**`, `app/web/deploy/**` (production deploy config)
- `.github/workflows/release.yml`, `.github/workflows/github-release.yml`, `.github/workflows/secrets-scan.yml`,
  `.github/scripts/release_log.py` (release = production deploy)

## Consult
<!-- Area → specialist agent (read-only, at PLAN). -->
| Area | Agent |
|---|---|
| architecture | `software-architect` |
| db | `database-optimizer` |
| api | `api-platform-engineer` |
| ui | `frontend-developer` |
| ux | `ux-architect` |
| security | `security-architect` |
| auth | `identity-access-engineer` |

## Review triggers
<!-- Run in parallel with `reviewer`. A 🔴 finding turns PASS into REWORK. -->
| Agent | Output file | Areas | Changed paths |
|---|---|---|---|
| `appsec-engineer` | `security-review.md` | security | `app/api/app/{auth,db,routers,core,services}/**`, `app/web/src/auth/**`, `app/web/src/api/**`, `app/web/deploy/**`, `.github/workflows/**`, `**/Dockerfile*` |

## Cost controls
<!-- Defaults shown; set `off` for projects that want the full loop on every ticket. -->
- Fast lane: `on` — Size XS/S tickets with Gate `none` skip consult; planner runs on sonnet.
- Small-diff review: `on` — diff < 100 changed lines and no High path → reviewer on sonnet.
- Max consultants: `2` per ticket (`0` = no limit).

## Model overrides
<!-- agent: model (opus | sonnet | haiku). Beats the agent file and Cost controls. Empty = kit defaults. -->
- —

## Batch
<!-- Used by /run-batch. -->
- Batch size: `5`
- Auto-merge Low: `off` — mirror of `auto_merge` in spaceM `bootstrap/projects.yaml`; only Ming changes it.
  `on` lets `/run-batch --auto-merge` squash-merge Low-tier PRs. Medium needs Ming's per-ticket "merge approved" in the
  batch approval round; High is never merged by an agent.
- Merge method: `squash`

## /solo limits
<!-- Besides ~50 lines / 3 files / High paths, /solo must stop for: -->
- Secrets, auth, data layer contracts.
- RLS / grants / DB role changes, storage-key ownership checks, the embedding model or dimension (768).

## Domain focus
<!-- Edge cases the planner and reviewer must cover. -->
- Access: owner vs shared viewer/editor (`can_access_meeting`), admin (`ricotdin:admin`) vs user; editor writes
  enforced in the API.
- Vietnamese diacritics in transcripts, search and exports; UTC vs UTC+7 dates (calendar, ICS).
- i18n: every UI string through i18next (`npm run lint` checks it).
- Long/empty recordings, failed pipeline steps, provider key pool exhausted, quota limits.

## Guardrails
<!-- Commands and actions agents must never run in this project. -->
- Never read `.env*` values; never touch hosting or production dashboards.
- Never connect to the shared/production Postgres (tests and CI use a container); never edit `0001_baseline.sql`.
- Never push `release/*` branches (a push deploys to production); never merge `release/1.1` into `main`.
- This kit runs next to the existing skills (`.claude/skills/ship-feature`, `fix-bug`, `add-feature`): one ticket
  goes through one loop only; keep `ai-instruction/tracking.md` in step when a kit ticket ships a feature row.
