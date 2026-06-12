module Continuity
  # Open-loop ledger (spec §12). Loops are deduplicated by normalized title +
  # project; re-detection refreshes last_seen_at instead of duplicating.
  # Nothing here notifies anyone — loops surface only on demand or at
  # agent preflight.
  class OpenLoopLedger
    STALE_AFTER_DAYS = 30

    def initialize(store:)
      @store = store
    end

    def record(title:, project:, status: "active", confidence: Confidence.for(:single_mention),
               reason_open: nil, suggested_next_action: nil, owner_or_agent: nil,
               chris_input_required: false, related_decisions: [], related_doctrine: [],
               related_files: [], related_commits: [], source_id: nil, metadata: {})
      key = dedup_key(project, title)
      existing = @store.find_by_dedup_key("open_loops", key)
      first_seen = existing ? existing["first_seen_at"] : Continuity.now
      # A loop that went dormant/lost/resolved and is detected again is
      # resurfacing; one Chris intentionally closed stays closed.
      if existing && %w[dormant lost resolved].include?(existing["status"])
        status = "resurfacing"
      elsif existing && existing["status"] == "intentionally_closed"
        status = "intentionally_closed"
      end

      record, = @store.upsert("open_loops", {
        "title" => title, "project" => project, "status" => status,
        "confidence" => confidence, "first_seen_at" => first_seen,
        "last_seen_at" => Continuity.now, "reason_open" => reason_open,
        "suggested_next_action" => suggested_next_action, "owner_or_agent" => owner_or_agent,
        "chris_input_required" => chris_input_required,
        "related_decisions" => related_decisions, "related_doctrine" => related_doctrine,
        "related_files" => related_files, "related_commits" => related_commits,
        "source_id" => source_id, "metadata" => metadata
      }, dedup_key: key)
      record
    end

    def resolve!(id)
      @store.update("open_loops", id, "status" => "resolved")
    end

    def close_intentionally!(id, reason: nil)
      @store.update("open_loops", id, "status" => "intentionally_closed", "reason_open" => reason)
    end

    # Active loops not seen recently drift to dormant rather than silently
    # staying "active" forever.
    def age!(now: Time.now.utc)
      @store.where("open_loops", status: "active").each do |loop_record|
        last_seen = Time.parse(loop_record["last_seen_at"]) rescue next
        if now - last_seen > STALE_AFTER_DAYS * 86_400
          @store.update("open_loops", loop_record["id"], "status" => "dormant")
        end
      end
    end

    def open(project: nil)
      records = @store.all("open_loops").select { |l| %w[active blocked resurfacing].include?(l["status"]) }
      records = records.select { |l| l["project"] == project } if project
      Confidence.rank(records, active_statuses: %w[blocked active resurfacing])
    end

    def blockers(project: nil)
      records = @store.where("open_loops", status: "blocked")
      records = records.select { |l| l["project"] == project } if project
      Confidence.rank(records, active_statuses: %w[blocked])
    end

    def by_status
      @store.all("open_loops").group_by { |l| l["status"] }
    end

    private

    def dedup_key(project, title)
      "loop:#{project}:#{title.downcase.gsub(/[^a-z0-9]+/, '-').gsub(/\A-+|-+\z/, '')[0, 120]}"
    end
  end
end
