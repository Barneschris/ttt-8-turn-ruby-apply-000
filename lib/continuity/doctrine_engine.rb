module Continuity
  # Doctrine Engine (spec §13). A doctrine is stronger than a decision:
  # promotion to accepted/active requires explicit acceptance or repeated
  # evidence (>= MIN_EVIDENCE corroborating sources). A single "maybe we
  # should..." stays an emerging candidate forever unless corroborated.
  class DoctrineEngine
    MIN_EVIDENCE = 2

    def initialize(store:)
      @store = store
    end

    def record(title:, project:, doctrine_type:, statement:, rationale: nil, principles: [],
               status: "emerging", confidence: Confidence.for(:single_mention),
               source_evidence: [], supersedes: nil, related_decisions: [],
               enforcement_notes: nil, conflict_terms: [], explicit_acceptance: false, metadata: {})
      key = dedup_key(project, title)
      existing = @store.find_by_dedup_key("doctrines", key)
      evidence = merge_evidence(existing, source_evidence)
      status, confidence = promote(status, confidence, evidence, explicit_acceptance)

      record, = @store.upsert("doctrines", {
        "title" => title, "project" => project, "doctrine_type" => doctrine_type,
        "statement" => statement, "rationale" => rationale, "principles" => principles,
        "status" => status, "confidence" => confidence, "source_evidence" => evidence,
        "supersedes" => supersedes, "superseded_by" => existing&.fetch("superseded_by", nil),
        "related_decisions" => related_decisions, "enforcement_notes" => enforcement_notes,
        "conflict_terms" => conflict_terms, "metadata" => metadata
      }, dedup_key: key)
      record
    end

    def supersede!(old_id, new_id)
      @store.update("doctrines", old_id, "status" => "superseded", "superseded_by" => new_id)
      @store.update("doctrines", new_id, "status" => "active", "supersedes" => old_id)
    end

    def active(project: nil)
      records = @store.all("doctrines").select { |d| %w[active accepted].include?(d["status"]) }
      records = records.select { |d| [project, "all"].include?(d["project"]) } if project
      Confidence.rank(records)
    end

    def emerging
      @store.where("doctrines", status: "emerging")
    end

    # Warnings for a task description that brushes against doctrine.
    def conflicts_for(text, project: nil)
      return [] if text.nil? || text.empty?

      active(project: project).filter_map do |doctrine|
        term = Array(doctrine["conflict_terms"]).find { |t| text.match?(/#{Regexp.escape(t)}/i) }
        next unless term

        { doctrine: doctrine["title"], term: term,
          warning: "This task mentions '#{term}', which may conflict with active doctrine '#{doctrine["title"]}': #{doctrine["statement"]}" }
      end
    end

    private

    def promote(status, confidence, evidence, explicit_acceptance)
      if explicit_acceptance
        [%w[superseded deprecated].include?(status) ? status : "active",
         [confidence, Confidence.for(:explicit_acceptance)].max]
      elsif evidence.size >= MIN_EVIDENCE && status == "emerging"
        ["accepted", [confidence, Confidence.for(:repeated_evidence)].max]
      else
        [status, confidence]
      end
    end

    def merge_evidence(existing, new_evidence)
      (Array(existing&.fetch("source_evidence", [])) + Array(new_evidence)).uniq
    end

    def dedup_key(project, title)
      "doctrine:#{project}:#{title.downcase.gsub(/[^a-z0-9]+/, '-').gsub(/\A-+|-+\z/, '')}"
    end
  end
end
