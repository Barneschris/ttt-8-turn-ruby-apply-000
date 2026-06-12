module Continuity
  # Foundational memory backfill (spec §3): Continuity OS must not start
  # empty. The doctrines, decisions, and preferences below are the "recent
  # accepted direction" items the v3 specification instructs us to preserve.
  # Their evidence is the specification document itself, so they carry
  # documentation-grade confidence (0.85), explicit-acceptance lifecycle
  # status, and a citation — not pretend git-grade certainty.
  #
  # ClaudeClaw projects named in the spec are registered with status
  # "unknown" and confidence 0.5 because no evidence for them exists in this
  # repository (see PLANNING.md, Pass 2); they ride along so the registry
  # survives the transplant into the real dashboard repo.
  module Seeds
    SPEC_EVIDENCE = "ClaudeClaw Continuity OS v3 specification (2026-06), §3 Known Recent Doctrines".freeze

    DOCTRINES = [
      {
        title: "ClaudeClaw UI Doctrine", project: "all", doctrine_type: "ui",
        statement: "ClaudeClaw is light-first; Liquid Glass / glassmorphism is the primary design language; mobile and desktop share one visual doctrine.",
        rationale: "Heavy dark buttons are design debt; Apple-like light surfaces and layered glass material are the accepted direction.",
        principles: [
          "Light-first interface", "Liquid Glass design language",
          "Glass via translucency, blur, rim light, saturation, depth, elevation, layered material",
          "Mobile/desktop visual parity", "Avoid heavy black buttons",
          "Liquid Glass Master Guide is source-of-truth design doctrine where present"
        ],
        enforcement_notes: "Do not redesign away from Liquid Glass; do not introduce heavy/dark control styling.",
        conflict_terms: ["dark theme", "dark-first", "black button", "heavy button", "dark button", "redesign away from glass"]
      },
      {
        title: "Inspo Doctrine", project: "all", doctrine_type: "product",
        statement: "Art Inspo and Mockup Inspo are first-class systems with unified tagging and naming across mobile and desktop.",
        rationale: "Inspiration capture only works if mobile and desktop stay in parity and organization is automatic.",
        principles: [
          "Unified tagging conventions across mobile and desktop", "Multi-select filtering is required",
          "Public Domain becomes a primary category", "AI-assisted tagging improves organization",
          "Automatic descriptive naming: mockups = Color + Style + Room Type; art = Color + Style + Subject",
          "Tags cover subject, art format, art style, orientation, diptych/triptych",
          "Improvements on one platform are compared against the other"
        ],
        enforcement_notes: "Do not rebuild Inspo tags without loading the mobile/desktop parity doctrine.",
        conflict_terms: ["rebuild tags", "separate mobile tagging", "desktop-only tags"]
      },
      {
        title: "Listing Intelligence Doctrine", project: "all", doctrine_type: "data",
        statement: "Listings are canonical business entities; stats, ads, orders, production costs, and performance history all connect to listings through a normalized catalog.",
        rationale: "Treating listings as isolated rows fragments business intelligence.",
        principles: [
          "Listing Explorer is a foundational navigation layer",
          "Normalized catalog architecture", "Physical vs digital Frame TV listings handled distinctly",
          "Missing artwork numbers fall back to Etsy Listing ID and are flagged",
          "Artwork/image grids with bold white overlay identifiers where appropriate"
        ],
        enforcement_notes: "Do not treat listings as isolated rows; route new listing-adjacent data through the normalized catalog.",
        conflict_terms: ["isolated listing", "separate listing table", "bypass catalog"]
      },
      {
        title: "Ads Profitability Doctrine", project: "all", doctrine_type: "business",
        statement: "Ad revenue alone is not enough; ad profitability must subtract production costs, using backlogged order production costs for accuracy.",
        rationale: "Revenue without cost is a vanity metric; Ads Intelligence must connect to order economics and listing performance.",
        principles: [
          "Profit = ad revenue minus production cost", "Backlogged order costs feed profit metrics",
          "Etsy ad sync and stats sync integrate rather than living separately",
          "Ads Intelligence connects to listing intelligence"
        ],
        enforcement_notes: "Do not report ad performance as revenue-only.",
        conflict_terms: ["revenue only", "ignore production cost"]
      },
      {
        title: "iOS Companion App Doctrine", project: "all", doctrine_type: "product",
        statement: "The iOS app is a mobile companion for ClaudeClaw, not just an uploader; capture flows sync with desktop and data models stay compatible.",
        rationale: "Share Extension intake, screenshot filing, and inspiration capture extend ClaudeClaw to mobile.",
        principles: [
          "Share Extension intake matters", "Mobile capture syncs with desktop workflows",
          "Supports inspiration capture, screenshot filing, future workflow capture",
          "iOS and desktop data models remain compatible"
        ],
        enforcement_notes: "Do not fork the iOS data model away from desktop.",
        conflict_terms: ["uploader only", "ios-only model"]
      },
      {
        title: "Agent / Provider Doctrine", project: "all", doctrine_type: "agent",
        statement: "ClaudeClaw stays portable: Claude, Codex, Hermes, OpenRouter, and future agents work through shared orchestration, and every agent loads continuity context before work.",
        rationale: "Agents should inherit project doctrine, decisions, blockers, and open loops instead of making Chris restate history each session.",
        principles: [
          "Provider portability and hot-swapping", "Agent preflight retrieval before work",
          "Shared memory layer across agents", "No per-agent siloed project history"
        ],
        enforcement_notes: "New agent integrations must call the preflight service before meaningful work.",
        conflict_terms: ["skip preflight", "agent-specific memory silo", "hardcode provider"]
      },
      {
        title: "Memory Doctrine", project: "all", doctrine_type: "memory",
        statement: "Continuity is quiet by default: the system learns, reconciles, and retrieves internally; Chris is in the loop only on demand or when input is truly required. Obsidian is curated human memory; the database is canonical operational memory.",
        rationale: "The point is not 'notify Chris'; the point is 'future work starts smarter'.",
        principles: [
          "Quiet by default — no notification noise, no Telegram alerts, no unsolicited briefs",
          "Internal learning loop", "On-demand resurfacing",
          "Obsidian as curated human-readable memory", "Database as canonical operational memory"
        ],
        enforcement_notes: "Reject designs that add notification-heavy loops or dump raw logs into Obsidian.",
        conflict_terms: ["telegram alert", "morning brief", "push notification", "notify chris", "raw log dump", "dump logs into obsidian"]
      }
    ].freeze

    DECISIONS = [
      {
        title: "Obsidian is not the canonical database",
        decision: "The ClaudeClaw database is the canonical operational memory store; Brain is the relationship/retrieval layer; Vault/Obsidian receives curated notes only.",
        rationale: "Obsidian cannot carry event logs, confidence scoring, lifecycle, dedup, or ingestion state.",
        project: "continuity-os", impact: "Shapes every writer/exporter in Continuity OS."
      },
      {
        title: "Continuity OS is quiet by default",
        decision: "No notifications, alerts, or unsolicited briefs; memory surfaces on demand, at agent preflight, or when Chris's input is truly required.",
        rationale: "The loop belongs to the system by default, not to Chris.",
        project: "continuity-os", impact: "No notification pathways exist in V1 by design."
      },
      {
        title: "Listings are canonical business entities",
        decision: "Listing stats, ads, orders, production costs, and performance history connect to listings via the normalized catalog.",
        rationale: "Prevents fragmented business intelligence.",
        project: "listing-intelligence", impact: "All listing-adjacent features route through the catalog."
      },
      {
        title: "Missing artwork numbers fall back to Etsy Listing ID",
        decision: "Where artwork numbers are missing, use the Etsy Listing ID for now and flag the listing as needing additional information.",
        rationale: "Keeps the catalog complete while the gap is worked.",
        project: "listing-intelligence", impact: "Interim identifier policy.", review_needed: true
      },
      {
        title: "Login page archived",
        decision: "The previous login page was archived per the recorded dashboard decision.",
        rationale: "Recorded in the v3 spec's known-decision list; verify details in the real dashboard repo.",
        project: "claudeclaw-dashboard", impact: "Avoid resurrecting the archived login page.", review_needed: true
      },
      {
        title: "Continuity OS V1 ships as a portable Ruby library with an embedded versioned store",
        decision: "Because this repository is not the ClaudeClaw dashboard (no DB, no server), V1 is dependency-free Ruby with a versioned JSON store and an endpoint-shaped API facade, designed for transplant.",
        rationale: "Repository archaeology (PLANNING.md Pass 2) found none of the dashboard systems present here.",
        project: "continuity-os", impact: "Transplant maps collections to continuity_* tables and mounts the API facade."
      }
    ].freeze

    PREFERENCES = [
      { preference: "Avoid notification noise; quiet by default", category: "communication", scope: "all",
        applies_to: ["continuity-os", "claudeclaw-dashboard"], examples: ["No Telegram alerts", "No morning briefs"] },
      { preference: "Prefer light-first Liquid Glass UI", category: "design", scope: "ui",
        applies_to: ["claudeclaw-dashboard", "ios-inspo-app"], examples: ["Translucent layered surfaces", "Rim light and depth"] },
      { preference: "Avoid heavy black buttons", category: "design", scope: "ui",
        applies_to: ["claudeclaw-dashboard"], examples: ["No sad, heavy, black control styling"] },
      { preference: "Concise professional customer messages", category: "communication", scope: "customer-support",
        applies_to: ["inbox-mail"], examples: ["Short, warm, professional Gmail drafts"] },
      { preference: "Obsidian is human memory, not the canonical database", category: "architecture", scope: "memory",
        applies_to: ["continuity-os", "vault-obsidian-layer"], examples: ["Curated notes only", "No raw log dumps"] }
    ].freeze

    # Local projects have repo evidence; ClaudeClaw projects are spec-named
    # placeholders awaiting evidence in the real dashboard repo.
    LOCAL_PROJECTS = [
      { name: "Continuity OS", slug: "continuity-os", status: "active",
        summary: "ClaudeClaw's quiet operational memory layer: projects, decisions, doctrine, open loops, preflight." },
      { name: "Tic Tac Toe Turn (learn-co lab)", slug: "tic-tac-toe-turn", status: "dormant",
        summary: "The original learn-co curriculum lab this repository hosts; lib/turn.rb is an unimplemented student stub." },
      { name: "Repository Infrastructure", slug: "repo-infrastructure", status: "active",
        summary: "Gemfile, CI/learn config, licensing, and other repo plumbing." }
    ].freeze

    CLAUDECLAW_PROJECTS = [
      ["ClaudeClaw Dashboard", "claudeclaw-dashboard"], ["Mission OS", "mission-os"],
      ["Mission Board", "mission-board"], ["Button Registry", "button-registry"],
      ["Token Audit", "token-audit"], ["Skill Injection", "skill-injection"],
      ["Agent System", "agent-system"], ["Provider Hot Swap", "provider-hot-swap"],
      ["Brain Layer", "brain-layer"], ["Vault / Obsidian Layer", "vault-obsidian-layer"],
      ["Connections Layer", "connections-layer"], ["Listing Explorer", "listing-explorer"],
      ["Listing Intelligence", "listing-intelligence"], ["Ads Intelligence", "ads-intelligence"],
      ["Etsy Sales", "etsy-sales"], ["Production Tracking", "production-tracking"],
      ["Inbox / Mail", "inbox-mail"], ["Knowledge Layer", "knowledge-layer"],
      ["Inspo Desktop", "inspo-desktop"], ["iOS Inspo App", "ios-inspo-app"],
      ["Public Domain Workflow", "public-domain-workflow"],
      ["Glassmorphism / Liquid Glass UI", "liquid-glass-ui"]
    ].freeze

    def self.apply!(store:, source_id: nil)
      doctrines = DoctrineEngine.new(store: store)
      decisions = DecisionLedger.new(store: store)
      loops = OpenLoopLedger.new(store: store)

      DOCTRINES.each do |d|
        doctrines.record(**d, status: "accepted", confidence: Confidence.for(:docs),
                         source_evidence: [SPEC_EVIDENCE], explicit_acceptance: true)
      end

      DECISIONS.each do |d|
        decisions.record(**d, status: "active", confidence: Confidence.for(:docs),
                         source_id: source_id, metadata: { "evidence" => SPEC_EVIDENCE })
      end

      PREFERENCES.each do |p|
        store.upsert("preferences", {
          "preference" => p[:preference], "category" => p[:category], "scope" => p[:scope],
          "confidence" => Confidence.for(:docs), "first_seen_at" => Continuity.now,
          "last_confirmed_at" => Continuity.now, "source" => SPEC_EVIDENCE,
          "applies_to" => p[:applies_to], "examples" => p[:examples], "status" => "active"
        }, dedup_key: "preference:#{p[:preference].downcase.gsub(/[^a-z0-9]+/, '-')}")
      end

      LOCAL_PROJECTS.each do |p|
        store.upsert("projects", {
          "name" => p[:name], "slug" => p[:slug], "summary" => p[:summary],
          "status" => p[:status], "confidence" => Confidence.for(:git),
          "first_seen_at" => Continuity.now, "last_touched_at" => Continuity.now
        }, dedup_key: "project:#{p[:slug]}")
      end

      CLAUDECLAW_PROJECTS.each do |name, slug|
        store.upsert("projects", {
          "name" => name, "slug" => slug, "status" => "unknown",
          "summary" => "Known ClaudeClaw project named in the v3 specification; no evidence exists in this repository.",
          "confidence" => 0.5, "first_seen_at" => Continuity.now, "last_touched_at" => nil
        }, dedup_key: "project:#{slug}")
      end

      # The single most important open loop this build can record.
      loops.record(
        title: "Transplant Continuity OS into the real ClaudeClaw dashboard repository",
        project: "continuity-os", status: "blocked",
        confidence: Confidence.for(:git),
        reason_open: "This session's repo scope is barneschris/ttt-8-turn-ruby-apply-000 (a learn-co Ruby lab), not the ClaudeClaw dashboard the v3 spec describes.",
        suggested_next_action: "Open a session scoped to the actual ClaudeClaw dashboard repo, port lib/continuity, map store collections to continuity_* tables, and mount Continuity::API.",
        chris_input_required: true,
        related_files: ["lib/continuity.rb", "docs/continuity/PLANNING.md"]
      )
    end
  end
end
