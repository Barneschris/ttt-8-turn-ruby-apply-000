# Continuity OS v3 — Five Planning Passes

These passes were performed before any code was written, as required by the
Continuity OS v3 specification. Each pass reviews and refines the previous one.

---

## Pass 1: Goal Reconstruction

**The product goal, restated:** Chris's workday is one continuous effort spread
across many surfaces — Claude chats, Codex chats, Hermes/agent runs, git
commits, dashboard work, Obsidian notes, Brain records, missions. Context
created in one surface evaporates before the next surface needs it. Continuity
OS is the layer that quietly reconstructs, preserves, and retrieves that
context so future work — by Chris or by an agent — starts with the accumulated
intelligence of prior work.

**The real problem:** fragmentation. Five Claude chats and five Codex chats a
day means decisions, blockers, and momentum slip through the cracks. The
system must preserve *momentum*, not just facts: a future agent must not
accidentally undo a direction that took days to settle (e.g. redesigning away
from Liquid Glass, or making the memory system noisy).

**Why notification noise is the wrong solution:** pushing memory at Chris
recreates the fragmentation problem as interruption fatigue. The loop belongs
to the system. Memory surfaces only on demand (status questions), at agent
preflight, or when a true conflict/blocker requires Chris's input.

**Behavioral contracts:**
- Chris asks for status → answer from durable memory (projects, decisions,
  doctrines, open loops), ranked by confidence and lifecycle state.
- An agent starts work → preflight returns snapshot, active doctrine, active
  decisions, superseded decisions to avoid, open loops, blockers, preferences,
  recent git changes, and warnings.
- New work conflicts with an old decision/doctrine → a preflight *warning*,
  never a notification.

**Success:** statuses are answerable; agents preflight; open loops tracked;
decisions have lifecycle; doctrine preserved; Obsidian gets curated notes;
raw memory stays in the canonical store.

**Failure:** notification center; Obsidian as log dump; decisions without
status/confidence; proposed ideas indistinguishable from accepted doctrine;
agents that ignore memory.

---

## Pass 2: Repository Archaeology

A full audit of this repository was performed (file tree, git history, Gemfile,
specs, docs). Findings, classified per the spec:

| System named in the spec | Status in this repository |
|---|---|
| Dashboard pages / navigation | **not present** |
| Mission OS / Board / Templates / Runs / Scheduled Tasks | **not present** |
| Registered Actions / Button Registry / Token Audit | **not present** |
| Provider routing / agent routing / hot-swap seam | **not present** |
| Brain records / Vault / Obsidian integrations | **not present** |
| Listing Explorer / Ads Intelligence / Etsy Sales / Production | **not present** |
| Inbox / Mail / iOS Inspo / Desktop Inspo / Public Domain | **not present** |
| Database schemas / migrations / API routes / services | **not present** |
| Git history | **real** (learn-co curriculum history, 2016-era + auto-maintenance) |
| Ruby + RSpec toolchain | **real** (Ruby 3.3.6; repo bundler 2.0.1 is broken on Ruby 3.3) |
| `lib/turn.rb` tic-tac-toe lab | **real but unimplemented** (empty student stub; `spec/turn_spec.rb` fails by design) |

**Critical finding:** this repository
(`barneschris/ttt-8-turn-ruby-apply-000`) is a learn-co Ruby tic-tac-toe
lesson, **not** the ClaudeClaw dashboard the specification describes. The
session's repo scope is restricted to this repository only.

**Consequences for the design:**
- Systems to reuse: git, the repo file tree, RSpec conventions. Nothing else
  exists to extend.
- There is no SQL database or migration framework; the honest equivalent of
  "migrations using existing project conventions" is a **versioned embedded
  JSON store** with an explicit migration table in code.
- There is no HTTP server; the honest equivalent of "API endpoints" is an
  **endpoint-shaped facade** (`Continuity::API`) plus a CLI, ready to mount
  behind whatever server framework the real dashboard uses.
- All ClaudeClaw-specific sources (Claude/Codex/Hermes sessions, Mission OS,
  Brain/Vault, token usage) become **documented adapter stubs** with a shared
  interface (`discover` / `ingest` / `summarize` / `map_to_continuity_events`).
- The mismatch itself is first-class memory: it is recorded as the top open
  loop (`chris_input_required: true`) so the transplant into the real
  dashboard repo cannot slip through the cracks.

**Risks:** building against imagined ClaudeClaw internals (avoided by stubbing
at a clean seam); overbuilding (avoided by Pass 5 scope cut); polluting the
lab's own files (avoided: the lab is untouched, Continuity OS lives in
`lib/continuity/`, `bin/continuity`, `spec/continuity/`, `docs/continuity/`).

---

## Pass 3: Historical Backfill Design

Continuity OS must not start empty. Available evidence sources here:

1. **Git history** (high confidence, 0.95): commits → sources + events,
   changed files → project mapping, dates → project first_seen/last_touched.
2. **Repository structure** (high confidence): directories/files → Project
   Registry; TODO/FIXME markers and empty-but-spec'd lib files → open loops.
3. **The v3 specification itself** (documentation-grade confidence, ~0.85):
   the doctrines, decisions, and preferences it lists as "recent accepted
   direction" are backfilled with `source_type: docs`, explicit evidence
   citation, and lifecycle status `accepted`/`active`. Known ClaudeClaw
   projects named in the spec are registered with status `unknown` and
   moderate confidence (0.5) because **no repo evidence corroborates them
   here** — they exist so the registry is not empty and so the transplant
   carries them along.
4. **Adapter discovery**: every unavailable adapter (Claude, Codex, Hermes,
   Mission, Brain/Vault) generates a `blocked` open loop ("connect X").

Every backfilled item carries: source linkage, evidence text, timestamp where
available, confidence, project, lifecycle status. The backfill is idempotent:
every write goes through a deterministic dedup key (e.g. git SHA, doctrine
slug, normalized open-loop title + project), so running it twice updates
rather than duplicates.

---

## Pass 4: Memory Model Design

Canonical store collections (mirroring the spec's table list):
`ingestion_runs`, `sources`, `projects`, `events`, `decisions`, `open_loops`,
`doctrines`, `preferences`, `relationships`, `project_snapshots`,
`obsidian_exports`. All records carry `id`, `created_at`, `updated_at`,
`dedup_key`, `metadata`; domain records carry `confidence`, lifecycle
`status`, `project` (slug), and `source_id` linkage.

Lifecycle enums (validated on write):
- decisions: proposed, accepted, active, superseded, deprecated, rejected, unknown
- open loops: active, dormant, lost, resurfacing, blocked, resolved, intentionally_closed
- doctrines: emerging, accepted, active, superseded, deprecated
- projects: active, paused, dormant, archived, unknown
- events: shipped, changed, discussed, planned, blocked, deferred, decided,
  rejected, superseded, preference_learned, doctrine_detected, risk_detected
- sources: git, codex, claude, hermes, dashboard, mission, brain, vault,
  obsidian, docs, manual, inferred

Confidence bands (per spec §11): 0.95–1.0 git/migration/explicit acceptance;
0.75–0.9 docs/snapshots/repeated evidence; 0.5–0.75 Obsidian/Brain inference;
0.25–0.5 single mention/inferred; <0.25 stored only if useful. Retrieval sorts
active items by confidence so high-confidence active decisions outrank stale
low-confidence mentions.

Doctrine is stronger than a decision: promotion requires repeated evidence
(≥2 corroborating sources) or explicit acceptance; otherwise it stays
`emerging`. A newer decision/doctrine can supersede an older one, preserving
history (`supersedes` / `superseded_by`) without treating all history as
current truth.

---

## Pass 5: Implementation Plan Review (V1 scope cut)

Reviewing passes 1–4, the safest useful V1 for *this* repository:

**Build (real):** versioned JSON store + migration mechanism; git ingestion;
repo-structure ingestion; rule-based extraction; idempotent backfill runner;
foundational seed backfill; project registry + snapshots; decision lifecycle
service; open-loop ledger with dedup; doctrine engine with promotion rules;
confidence scoring; agent preflight service with warnings; workday
reconstruction (today / yesterday / this week / range); curated Obsidian
writer with safe local export fallback; `Continuity::API` facade; `bin/continuity`
CLI; RSpec coverage; documentation.

**Stub (clean, documented seams):** ClaudeSessionAdapter, CodexSessionAdapter,
HermesMemoryAdapter, MissionSystemAdapter, BrainVaultAdapter — each implements
`discover/ingest/summarize/map_to_continuity_events` and reports itself
unavailable until configured in the real ClaudeClaw environment.

**Explicitly not built (V2+):** HTTP server, vector search/embeddings,
AI-provider extraction (interface noted, V1 stays deterministic), dashboard
panel (no dashboard exists here), Telegram/notification anything (by doctrine).
