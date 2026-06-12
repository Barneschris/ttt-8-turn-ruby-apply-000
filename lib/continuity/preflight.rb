module Continuity
  # Agent preflight retrieval (spec §15). Every future agent calls this
  # before meaningful work so it inherits doctrine, decisions, open loops,
  # blockers, and preferences instead of asking Chris to restate history.
  class Preflight
    def initialize(store:, repo_root: Continuity.repo_root)
      @store = store
      @repo_root = repo_root
      @decisions = DecisionLedger.new(store: store)
      @loops = OpenLoopLedger.new(store: store)
      @doctrines = DoctrineEngine.new(store: store)
    end

    def run(project:, task: nil, files: [], agent: nil, provider: nil)
      slug = resolve_slug(project)
      project_record = @store.find_by_dedup_key("projects", "project:#{slug}")
      snapshot = latest_snapshot(slug)

      active_doctrine = @doctrines.active(project: slug)
      active_decisions = @decisions.active(project: slug)
      superseded = @decisions.superseded(project: slug)
      open_loops = @loops.open(project: slug)
      blockers = @loops.blockers(project: slug)

      {
        "project" => project_record,
        "snapshot" => snapshot,
        "current_doctrine" => active_doctrine,
        "active_decisions" => active_decisions,
        "superseded_decisions_to_avoid" => superseded,
        "open_loops" => open_loops,
        "blockers" => blockers,
        "related_projects" => related_projects(slug),
        "relevant_preferences" => @store.where("preferences", status: "active"),
        "recent_git_changes" => recent_git(files),
        "notes" => brain_vault_notes,
        "warnings" => warnings(slug, task, files, project_record, active_decisions, open_loops, blockers),
        "requested_by" => { "agent" => agent, "provider" => provider, "task" => task }
      }
    end

    private

    def resolve_slug(project)
      slug = project.to_s.downcase.gsub(/[^a-z0-9]+/, "-")
      return slug if @store.find_by_dedup_key("projects", "project:#{slug}")

      by_name = @store.all("projects").find { |p| p["name"].to_s.casecmp?(project.to_s) }
      by_name ? by_name["slug"] : slug
    end

    def latest_snapshot(slug)
      @store.where("project_snapshots", project: slug).max_by { |s| s["as_of"].to_s }
    end

    def related_projects(slug)
      @store.all("relationships")
            .select { |r| [r["from"], r["to"]].include?(slug) }
            .map { |r| r["from"] == slug ? r["to"] : r["from"] }.uniq
    end

    def recent_git(files)
      git = Ingestion::GitIngestion.new(store: @store, repo_root: @repo_root, limit: 15)
      return [] unless git.available?

      git.commits.select do |c|
        files.empty? || c[:files].any? { |f| files.any? { |wanted| f.include?(wanted) } }
      end.first(10).map { |c| { "sha" => c[:sha][0, 10], "subject" => c[:subject], "date" => c[:date] } }
    end

    # Curated Brain/Vault references when that adapter is connected; [] here.
    def brain_vault_notes
      adapter = Adapters::BrainVaultAdapter.new(store: @store)
      adapter.discover[:available] ? @store.where("sources", source_type: "brain") : []
    end

    def warnings(slug, task, files, project_record, active_decisions, open_loops, blockers)
      warnings = @doctrines.conflicts_for(task, project: slug).map { |c| c[:warning] }

      if project_record.nil?
        warnings << "Project '#{slug}' is not in the registry; this agent should review related project context first."
      elsif project_record["status"] == "unknown"
        warnings << "Project '#{slug}' has no evidence in this repository (status: unknown); its memory comes from the v3 spec backfill only."
      end

      touched_loops = open_loops.select do |l|
        files.any? { |f| Array(l["related_files"]).any? { |lf| lf.include?(f) || f.include?(lf) } }
      end
      touched_loops.each { |l| warnings << "This task touches an area with an unresolved open loop: #{l["title"]}" }
      warnings << "This project has #{open_loops.size} unresolved open loop(s); review before starting." if open_loops.any? && touched_loops.empty?

      blockers.each { |b| warnings << "Known blocker: #{b["title"]}" }

      stale = active_decisions.select { |d| d["review_needed"] }
      stale.each { |d| warnings << "Decision '#{d["title"]}' is flagged for review; verify it still holds." }

      warnings
    end
  end
end
