module Continuity
  # Historical backfill runner (spec §7). Idempotent: every write inside is
  # an upsert keyed on a deterministic dedup key, so running it twice
  # refreshes memory instead of duplicating it.
  class Backfill
    def initialize(store:, repo_root: Continuity.repo_root)
      @store = store
      @repo_root = repo_root
    end

    def adapters
      [
        Adapters::ClaudeSessionAdapter.new(store: @store),
        Adapters::CodexSessionAdapter.new(store: @store),
        Adapters::HermesMemoryAdapter.new(store: @store),
        Adapters::MissionSystemAdapter.new(store: @store),
        Adapters::BrainVaultAdapter.new(store: @store)
      ]
    end

    def run!
      run = @store.insert("ingestion_runs", {
        "status" => "running", "started_at" => Continuity.now,
        "repo_root" => @repo_root, "steps" => []
      })
      steps = []

      steps << step("repo_structure") do
        Ingestion::RepoStructureIngestion.new(store: @store, repo_root: @repo_root)
                                         .run(ingestion_run_id: run["id"])
      end
      steps << step("git_history") do
        Ingestion::GitIngestion.new(store: @store, repo_root: @repo_root)
                               .run(ingestion_run_id: run["id"])
      end
      steps << step("adapter_discovery") { discover_adapters(run["id"]) }
      steps << step("foundational_seeds") { Seeds.apply!(store: @store) ; { applied: true } }
      steps << step("project_reconstruction") { reconstruct_projects }
      steps << step("open_loop_aging") { OpenLoopLedger.new(store: @store).age! ; { aged: true } }
      steps << step("project_snapshots") { write_snapshots(run["id"]) }

      status = steps.any? { |s| s["status"] == "failed" } ? "completed_with_errors" : "completed"
      @store.update("ingestion_runs", run["id"],
                    "status" => status, "finished_at" => Continuity.now,
                    "steps" => steps, "counts" => counts)
    end

    def counts
      Schema::COLLECTIONS.to_h { |c| [c, @store.count(c)] }
    end

    private

    def step(name)
      { "step" => name, "status" => "ok", "result" => yield }
    rescue StandardError => e
      { "step" => name, "status" => "failed", "error" => "#{e.class}: #{e.message}" }
    end

    # Unconnected adapters are themselves open loops: memory sources that
    # exist in Chris's world but aren't feeding continuity yet.
    def discover_adapters(run_id)
      loops = OpenLoopLedger.new(store: @store)
      adapters.map do |adapter|
        info = adapter.discover
        if info[:available]
          adapter.ingest(ingestion_run_id: run_id)
        else
          loops.record(
            title: "Connect #{adapter.name} to Continuity OS",
            project: "continuity-os", status: "blocked",
            confidence: Confidence.for(:docs),
            reason_open: info[:reason],
            suggested_next_action: info[:config_hint]
          )
        end
        { adapter: adapter.name, available: info[:available] }
      end
    end

    # Refresh first_seen/last_touched from git evidence for projects that
    # actually appear in this repository's history.
    def reconstruct_projects
      git = Ingestion::GitIngestion.new(store: @store, repo_root: @repo_root)
      return { available: false } unless git.available?

      touched = Hash.new { |h, k| h[k] = [] }
      git.commits.each { |c| touched[ProjectMapper.project_for_files(c[:files])] << c[:date] }

      touched.each do |slug, dates|
        project = @store.find_by_dedup_key("projects", "project:#{slug}")
        next unless project

        @store.update("projects", project["id"],
                      "first_seen_at" => dates.compact.min || project["first_seen_at"],
                      "last_touched_at" => dates.compact.max || project["last_touched_at"])
      end
      { projects_touched: touched.keys }
    end

    def write_snapshots(run_id)
      loops = OpenLoopLedger.new(store: @store)
      decisions = DecisionLedger.new(store: @store)
      doctrines = DoctrineEngine.new(store: @store)
      day = Continuity.now[0, 10]

      @store.all("projects").each do |project|
        slug = project["slug"]
        events = @store.where("events", project_id: slug)
                       .sort_by { |e| e["occurred_at"].to_s }.last(10)
        snapshot = {
          "project" => slug, "status" => project["status"],
          "summary" => project["summary"], "as_of" => Continuity.now,
          "ingestion_run_id" => run_id,
          "recent_events" => events.map { |e| { "type" => e["event_type"], "title" => e["title"], "at" => e["occurred_at"] } },
          "open_loops" => loops.open(project: slug).map { |l| l["title"] },
          "blockers" => loops.blockers(project: slug).map { |l| l["title"] },
          "active_decisions" => decisions.active(project: slug).map { |d| d["title"] },
          "doctrines" => doctrines.active(project: slug).map { |d| d["title"] }
        }
        @store.upsert("project_snapshots", snapshot, dedup_key: "snapshot:#{slug}:#{day}")
      end
      { snapshots: @store.count("project_snapshots") }
    end
  end
end
