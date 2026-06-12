module Continuity
  # Endpoint-shaped facade (spec §17). This repository has no HTTP server,
  # so each method below maps 1:1 onto the intended route and returns
  # JSON-serializable data; the real dashboard mounts these behind its own
  # router. Raw logs/sources are not exposed by the read endpoints.
  #
  #   GET  /api/continuity/status            -> status
  #   GET  /api/continuity/projects          -> projects
  #   GET  /api/continuity/projects/:slug    -> project(slug)
  #   GET  /api/continuity/events            -> events
  #   GET  /api/continuity/decisions         -> decisions
  #   GET  /api/continuity/open-loops        -> open_loops
  #   GET  /api/continuity/doctrines         -> doctrines
  #   GET  /api/continuity/preferences       -> preferences
  #   GET  /api/continuity/reconstruct       -> reconstruct(date:/from:/to:)
  #   POST /api/continuity/ingest            -> ingest!
  #   POST /api/continuity/backfill          -> backfill!
  #   POST /api/continuity/preflight         -> preflight(...)
  #   POST /api/continuity/export/obsidian   -> export_obsidian!
  class API
    def initialize(store: Store.new, repo_root: Continuity.repo_root)
      @store = store
      @repo_root = repo_root
    end

    def status
      last_run = @store.all("ingestion_runs").max_by { |r| r["started_at"].to_s }
      {
        "schema_version" => @store.schema_version,
        "counts" => Schema::COLLECTIONS.to_h { |c| [c, @store.count(c)] },
        "last_ingestion_run" => last_run && last_run.slice("id", "status", "started_at", "finished_at"),
        "obsidian_export_path" => Continuity.obsidian_export_path
      }
    end

    def projects
      Confidence.rank(@store.all("projects"), active_statuses: %w[active])
    end

    def project(slug)
      project = @store.find_by_dedup_key("projects", "project:#{slug}")
      return nil unless project

      project.merge(
        "snapshot" => @store.where("project_snapshots", project: slug).max_by { |s| s["as_of"].to_s },
        "open_loops" => OpenLoopLedger.new(store: @store).open(project: slug),
        "decisions" => DecisionLedger.new(store: @store).active(project: slug),
        "doctrines" => DoctrineEngine.new(store: @store).active(project: slug)
      )
    end

    def events(project: nil, limit: 50)
      records = @store.all("events")
      records = records.select { |e| e["project_id"] == project } if project
      records.sort_by { |e| e["occurred_at"].to_s }.last(limit).reverse
    end

    def decisions(project: nil, status: nil)
      ledger = DecisionLedger.new(store: @store)
      records = ledger.all(project: project)
      records = records.select { |d| d["status"] == status } if status
      records
    end

    def open_loops(project: nil)
      OpenLoopLedger.new(store: @store).open(project: project)
    end

    def doctrines(project: nil)
      DoctrineEngine.new(store: @store).active(project: project)
    end

    def preferences
      @store.where("preferences", status: "active")
    end

    def reconstruct(date: nil, from: nil, to: nil)
      engine = Reconstruction.new(store: @store)
      return engine.range(from: from, to: to) if from && to
      return engine.range(from: date, to: date) if date

      engine.today
    end

    def ingest!
      backfill! # V1: incremental ingest and backfill share the idempotent runner.
    end

    def backfill!
      Backfill.new(store: @store, repo_root: @repo_root).run!
    end

    def preflight(project:, task: nil, files: [], agent: nil, provider: nil)
      Preflight.new(store: @store, repo_root: @repo_root)
               .run(project: project, task: task, files: files, agent: agent, provider: provider)
    end

    def export_obsidian!
      ObsidianWriter.new(store: @store).export_all!
    end
  end
end
