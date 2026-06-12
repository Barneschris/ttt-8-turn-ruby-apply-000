module Continuity
  # Canonical collections and lifecycle vocabularies. Writes are validated
  # against these so a proposed idea can never silently masquerade as an
  # accepted doctrine.
  module Schema
    COLLECTIONS = %w[
      ingestion_runs sources projects events decisions open_loops
      doctrines preferences relationships project_snapshots obsidian_exports
    ].freeze

    SOURCE_TYPES = %w[
      git codex claude hermes dashboard mission brain vault obsidian docs manual inferred
    ].freeze

    EVENT_TYPES = %w[
      shipped changed discussed planned blocked deferred decided rejected
      superseded preference_learned doctrine_detected risk_detected
    ].freeze

    DECISION_STATUSES  = %w[proposed accepted active superseded deprecated rejected unknown].freeze
    OPEN_LOOP_STATUSES = %w[active dormant lost resurfacing blocked resolved intentionally_closed].freeze
    DOCTRINE_STATUSES  = %w[emerging accepted active superseded deprecated].freeze
    PROJECT_STATUSES   = %w[active paused dormant archived unknown].freeze
    DOCTRINE_TYPES     = %w[ui data product workflow agent memory business].freeze

    STATUS_FIELDS = {
      "sources"    => ["source_type", SOURCE_TYPES],
      "events"     => ["event_type", EVENT_TYPES],
      "decisions"  => ["status", DECISION_STATUSES],
      "open_loops" => ["status", OPEN_LOOP_STATUSES],
      "doctrines"  => ["status", DOCTRINE_STATUSES],
      "projects"   => ["status", PROJECT_STATUSES]
    }.freeze

    def self.validate!(collection, attrs)
      raise ValidationError, "unknown collection #{collection}" unless COLLECTIONS.include?(collection)
      field, allowed = STATUS_FIELDS[collection]
      return attrs unless field

      value = attrs[field] || attrs[field.to_sym]
      if value && !allowed.include?(value.to_s)
        raise ValidationError, "#{collection}.#{field} must be one of #{allowed.join(', ')} (got #{value.inspect})"
      end
      attrs
    end
  end
end
