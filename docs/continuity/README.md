# ClaudeClaw Continuity OS v3 — V1 Implementation

Continuity OS is ClaudeClaw's quiet operational memory layer. It preserves
projects, decisions, doctrines, open loops, blockers, and preferences across
Claude chats, Codex chats, Hermes/agent runs, git activity, missions, and
notes — so that future work (by Chris or by an agent) starts with the
accumulated intelligence of prior work instead of a blank context window.

**What it is not:** a notification system, a morning-brief generator, a raw
log dump, or Obsidian pretending to be a database.

> ⚠ **Read this first — repository mismatch.** This V1 was built inside
> `barneschris/ttt-8-turn-ruby-apply-000`, a learn-co Ruby tic-tac-toe lab,
> because that was the only repository in the session's scope. It is **not**
> the ClaudeClaw dashboard. The implementation is therefore a portable,
> dependency-free Ruby library designed for transplant. The mismatch is
> recorded in memory itself as a blocked open loop with
> `chris_input_required: true`. See `PLANNING.md` (Pass 2) for the full
> repository archaeology.

## Design principles

- **Quiet by default.** There are no notification pathways in the codebase —
  no alerts, no Telegram, no unsolicited briefs. Memory surfaces in exactly
  three ways: Chris asks (CLI/API), an agent preflights, or a curated note is
  exported on demand. This is enforced doctrine: a preflight task that
  mentions notification mechanisms gets a doctrine-conflict warning.
- **Obsidian is not the canonical database.** The embedded store
  (`.continuity/store.json`) is canonical operational memory. The Obsidian
  writer produces *curated, human-readable prose notes only* — there is a test
  asserting no exported note is a raw JSON dump. Brain (when connected) is the
  relationship/retrieval layer; this V1 reserves the `relationships`
  collection and the `BrainVaultAdapter` seam for it.
- **Preserve momentum, not just facts.** Doctrine records carry
  `enforcement_notes` and `conflict_terms`; agent preflight checks new task
  descriptions against them so settled directions (Liquid Glass, quiet
  memory, canonical listings…) don't get accidentally unwound.

## Architecture

```
lib/continuity.rb                 entry point + configuration
lib/continuity/
  schema.rb                       collections + lifecycle vocabularies
  store.rb                        canonical store (versioned, migrated, atomic writes)
  confidence.rb                   confidence bands + retrieval ranking
  extraction.rb                   deterministic rule-based classifier
  project_mapper.rb               file path -> project slug mapping
  ingestion/git_ingestion.rb      commits -> sources + events (confidence 0.95)
  ingestion/repo_structure_ingestion.rb  repo scan -> registry evidence + open loops
  adapters/*.rb                   Claude/Codex/Hermes/Mission/BrainVault seams (stubs)
  seeds.rb                        foundational backfill from the v3 spec
  decision_ledger.rb              decision lifecycle (propose/accept/supersede)
  open_loop_ledger.rb             open-loop lifecycle, dedup, aging
  doctrine_engine.rb              doctrine promotion + conflict detection
  backfill.rb                     idempotent historical backfill runner
  preflight.rb                    agent preflight retrieval
  reconstruction.rb               workday reconstruction engine
  obsidian_writer.rb              curated note exporter
  api.rb                          endpoint-shaped facade
bin/continuity                    CLI
spec/continuity/                  test suite (65 examples)
```

### The store and "migrations"

This repo has no SQL database, so the canonical store is a versioned embedded
JSON document store (`Continuity::Store`). `Store::MIGRATIONS` is an explicit,
ordered migration table applied on load — the moral equivalent of schema
migrations, with a test covering upgrade from older files. On transplant, each
collection maps 1:1 to a `continuity_*` table:
`continuity_ingestion_runs`, `continuity_sources`, `continuity_projects`,
`continuity_events`, `continuity_decisions`, `continuity_open_loops`,
`continuity_doctrines`, `continuity_preferences`, `continuity_relationships`,
`continuity_project_snapshots`, `continuity_obsidian_exports`.

### Confidence scoring

Per the spec: 0.95+ git/migrations/explicit acceptance; 0.75–0.9 docs and
repeated evidence; 0.5–0.75 Obsidian/Brain inference; 0.25–0.5 single
mentions; <0.25 stored only if useful. `Confidence.rank` sorts active/accepted
records first, then by confidence, so high-confidence active decisions always
outrank old low-confidence mentions.

### Decision lifecycle

`proposed → accepted/active`, with `supersede!` preserving history: the old
decision keeps its record, gains `superseded_by`, and disappears from default
retrieval. "Maybe we should add X" stays `proposed` and never surfaces as
doctrine.

### Doctrine engine

A doctrine is stronger than a decision. Promotion to `accepted` requires ≥2
pieces of corroborating evidence; promotion to `active` requires explicit
acceptance. Doctrines carry principles, rationale, evidence, enforcement
notes, and `conflict_terms` used by preflight warnings.

### Open loops

Detected from TODO/FIXME/HACK markers, empty-but-spec'd lib files, and
unconnected adapters; deduplicated by normalized title + project. Redetected
dormant/resolved loops become `resurfacing`; `intentionally_closed` loops stay
closed; active loops unseen for 30 days age to `dormant`. Loops are never
pushed at Chris — they appear on demand and in preflight.

### Historical backfill

`Continuity::Backfill#run!` creates an ingestion run, scans the repo, ingests
git history, discovers adapters, applies the foundational seeds, reconstructs
project first-seen/last-touched from git evidence, ages loops, and writes one
snapshot per project per day. **Idempotent:** every write is an upsert on a
deterministic dedup key; the test suite runs it twice and asserts counts don't
grow.

The foundational seeds preserve the doctrines the v3 spec lists as accepted:
ClaudeClaw UI (light-first Liquid Glass), Inspo, Listing Intelligence, Ads
Profitability, iOS Companion, Agent/Provider, and Memory doctrine — each with
documentation-grade confidence (0.85→0.95 on explicit acceptance) and the spec
cited as evidence. ClaudeClaw projects named in the spec are registered with
status `unknown` (no evidence exists in this repo) so they survive transplant
without pretending to be verified.

## Usage

```bash
bin/continuity backfill                 # run the idempotent backfill
bin/continuity status                   # store + ingestion health
bin/continuity projects [slug]          # project registry / detail
bin/continuity decisions --status active
bin/continuity open-loops [--project continuity-os]
bin/continuity doctrines
bin/continuity preferences
bin/continuity reconstruct              # today
bin/continuity reconstruct --date 2026-06-11
bin/continuity reconstruct --from 2026-06-08 --to 2026-06-12
bin/continuity reconstruct --week
bin/continuity preflight --project listing-intelligence \
  --task "rework listing stats" --files lib/listings.rb --agent codex
bin/continuity export-obsidian          # write curated notes
```

### How agents call preflight

Before meaningful work, every agent should run:

```ruby
api = Continuity::API.new
context = api.preflight(project: "listing-intelligence",
                        task: "rework the stats page",
                        files: ["lib/listings.rb"],
                        agent: "codex", provider: "openai")
```

The result contains the project snapshot, current doctrine, active decisions,
superseded decisions to avoid, open loops, blockers, related projects,
preferences, recent git changes, and warnings (doctrine conflicts, open loops
in the touched area, review-flagged decisions, known blockers).

### API facade ↔ intended routes

`Continuity::API` methods map 1:1 onto the spec's endpoints
(`GET /api/continuity/status` → `#status`, `POST /api/continuity/preflight` →
`#preflight`, etc. — see the comment in `lib/continuity/api.rb`). When
transplanted, mount them behind the dashboard's router. Read endpoints do not
expose raw sources/logs.

### Configuring Obsidian export

Set `CONTINUITY_OBSIDIAN_PATH` to your vault (e.g.
`~/Obsidian/ClaudeClaw`). Unset, notes go to the safe local fallback
`.continuity/obsidian-export/`. Notes written: `Continuity/Daily/<date>.md`,
`Continuity/Projects/<slug>.md`, `Continuity/Doctrine/<slug>.md`,
`Continuity/Decisions/<slug>.md`, `Continuity/Open Loops.md`.

Other configuration: `CONTINUITY_DATA_DIR` (store location, default
`.continuity/`), `CONTINUITY_REPO_ROOT`, and the adapter paths below.

### Connecting future adapters

Each adapter implements `discover / ingest / summarize /
map_to_continuity_events` (see `adapters/base_adapter.rb`):

| Adapter | Connect by | Status |
|---|---|---|
| `ClaudeSessionAdapter` | `CONTINUITY_CLAUDE_SESSIONS_PATH` → exported transcripts | stub |
| `CodexSessionAdapter` | `CONTINUITY_CODEX_SESSIONS_PATH` → exported transcripts | stub |
| `HermesMemoryAdapter` | `CONTINUITY_HERMES_MEMORY_PATH` → memory export | stub |
| `MissionSystemAdapter` | dashboard DB (`mission_runs`, `scheduled_tasks`, `registered_actions`, `token_usage`) | stub |
| `BrainVaultAdapter` | `CONTINUITY_VAULT_PATH` → vault root (curated summaries only, never raw dumps) | stub |

Until connected, each unconnected adapter is tracked as a blocked open loop so
the gap itself cannot be forgotten.

## Testing

```bash
bundle install
bundle exec rspec          # full suite: lab + continuity, 78 examples
bundle exec rspec spec/continuity   # continuity only, 65 examples
```

Three pre-existing repo issues were fixed alongside this work so the whole
suite runs green: `lib/turn.rb` was an empty student stub (implemented,
closing the open loop the backfill detected), `spec_helper.rb` used
`config.order = :default` (removed in modern RSpec; now `:defined`), and
`Gemfile.lock` pinned bundler 2.0.1, which is broken under Ruby 3.3
(regenerated with a current bundler).

## What V1 supports vs. what's future work

**Fully supported sources:** git history, repository structure, the v3
specification backfill, manual entries via the ledgers.

**Stubbed:** Claude/Codex/Hermes sessions, Mission OS, Brain/Vault (table
above).

**V2/V3 roadmap:** direct Claude/Codex chat ingestion; Hermes memory
integration; richer Brain semantic graph + `relationships` population; vector
search/embeddings; stale-decision detection and doctrine confidence evolution;
cross-decision conflict detection; project timeline visualization; "why did we
decide this?" and "what changed this week?" query modes; mobile/iOS continuity
capture and screenshot/prompt ingestion; customer-support workflow memory;
Etsy/listing/ads intelligence integration; richer Obsidian templates;
agent-specific memory scopes and per-project memory policies; governance and
privacy controls; AI-assisted extraction behind the deterministic
`Extraction.classify` contract; a quiet, glass-consistent dashboard panel once
this lives in the real dashboard repo.
