module Continuity
  # Confidence bands per the v3 spec. Retrieval sorts by lifecycle first,
  # confidence second, so a high-confidence active decision always outranks
  # an old low-confidence mention.
  module Confidence
    BANDS = {
      git: 0.95, migration: 0.95, database: 0.95, explicit_acceptance: 0.95,
      docs: 0.85, project_snapshot: 0.8, mission_run: 0.8, repeated_evidence: 0.85,
      obsidian: 0.6, brain: 0.6, partial_log: 0.55,
      single_mention: 0.4, ambiguous: 0.3, inferred: 0.35,
      low: 0.2
    }.freeze

    def self.for(kind)
      BANDS.fetch(kind.to_sym, BANDS[:single_mention])
    end

    def self.label(score)
      case score
      when 0.95.. then "verified"
      when 0.75...0.95 then "documented"
      when 0.5...0.75 then "noted"
      when 0.25...0.5 then "mentioned"
      else "low"
      end
    end

    # Sort helper: active/accepted first, then by confidence descending.
    def self.rank(records, active_statuses: %w[active accepted])
      records.sort_by do |r|
        [active_statuses.include?(r["status"].to_s) ? 0 : 1, -(r["confidence"] || 0).to_f]
      end
    end
  end
end
