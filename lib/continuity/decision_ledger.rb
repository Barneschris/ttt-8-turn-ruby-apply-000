module Continuity
  # Decision lifecycle (spec §10). History is preserved but never confused
  # with current truth: a superseded decision keeps its record and gains a
  # superseded_by link; only accepted/active decisions surface by default.
  class DecisionLedger
    def initialize(store:)
      @store = store
    end

    def record(title:, decision:, project:, status: "proposed", confidence: Confidence.for(:single_mention),
               rationale: nil, made_at: Continuity.now, source_id: nil, impact: nil,
               related_doctrine: [], related_open_loops: [], review_needed: false, metadata: {})
      record, = @store.upsert("decisions", {
        "title" => title, "decision" => decision, "rationale" => rationale,
        "project" => project, "status" => status, "confidence" => confidence,
        "made_at" => made_at, "source_id" => source_id,
        "supersedes" => nil, "superseded_by" => nil,
        "related_doctrine" => related_doctrine, "related_open_loops" => related_open_loops,
        "impact" => impact, "review_needed" => review_needed, "metadata" => metadata
      }, dedup_key: dedup_key(project, title))
      record
    end

    def accept!(id)
      @store.update("decisions", id, "status" => "active", "confidence" => Confidence.for(:explicit_acceptance))
    end

    def reject!(id)
      @store.update("decisions", id, "status" => "rejected")
    end

    # The new decision becomes active; the old one is preserved as history.
    def supersede!(old_id, new_id)
      old_record = @store.find("decisions", old_id)
      new_record = @store.find("decisions", new_id)
      raise Error, "both decisions must exist" unless old_record && new_record

      @store.update("decisions", old_id, "status" => "superseded", "superseded_by" => new_id)
      @store.update("decisions", new_id, "status" => "active", "supersedes" => old_id)
    end

    def active(project: nil)
      select_ranked(%w[active accepted], project: project)
    end

    def superseded(project: nil)
      select_ranked(%w[superseded deprecated rejected], project: project)
    end

    def all(project: nil)
      records = @store.all("decisions")
      records = records.select { |d| d["project"] == project } if project
      Confidence.rank(records)
    end

    private

    def select_ranked(statuses, project:)
      records = @store.all("decisions").select { |d| statuses.include?(d["status"]) }
      records = records.select { |d| d["project"] == project } if project
      Confidence.rank(records)
    end

    def dedup_key(project, title)
      "decision:#{project}:#{title.downcase.gsub(/[^a-z0-9]+/, '-').gsub(/\A-+|-+\z/, '')}"
    end
  end
end
