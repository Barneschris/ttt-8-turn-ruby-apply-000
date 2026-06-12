module Continuity
  # Canonical operational memory store.
  #
  # This repository has no SQL database or migration framework (see
  # docs/continuity/PLANNING.md, Pass 2), so the canonical store is a
  # versioned embedded JSON document store with an explicit migration table.
  # When transplanted into the real ClaudeClaw dashboard, each collection
  # maps 1:1 onto a continuity_* table.
  class Store
    SCHEMA_VERSION = 1

    MIGRATIONS = {
      1 => lambda do |data|
        data["collections"] ||= {}
        Schema::COLLECTIONS.each { |c| data["collections"][c] ||= [] }
      end
      # Future versions: 2 => ->(data) { ... }. Applied in order on load.
    }.freeze

    attr_reader :path

    def initialize(path: File.join(Continuity.data_dir, "store.json"))
      @path = path
      @data = load_data
    end

    def schema_version
      @data["schema_version"]
    end

    def all(collection)
      collection_for(collection).map(&:dup)
    end

    def count(collection)
      collection_for(collection).size
    end

    def find(collection, id)
      record = collection_for(collection).find { |r| r["id"] == id }
      record&.dup
    end

    def find_by_dedup_key(collection, dedup_key)
      record = collection_for(collection).find { |r| r["dedup_key"] == dedup_key }
      record&.dup
    end

    def where(collection, filters = {})
      collection_for(collection).select do |record|
        filters.all? { |k, v| record[k.to_s] == v }
      end.map(&:dup)
    end

    def insert(collection, attrs)
      record = normalize(collection, attrs)
      collection_for(collection) << record
      save!
      record.dup
    end

    # Idempotent write. Returns [record, created?]. Existing records are
    # updated in place (preserving id/created_at) rather than duplicated.
    def upsert(collection, attrs, dedup_key:)
      existing = collection_for(collection).find { |r| r["dedup_key"] == dedup_key }
      if existing
        updatable = normalize(collection, attrs)
        updatable.delete("id")
        updatable.delete("created_at")
        existing.merge!(updatable, "dedup_key" => dedup_key, "updated_at" => Continuity.now)
        save!
        [existing.dup, false]
      else
        record = normalize(collection, attrs.merge("dedup_key" => dedup_key))
        collection_for(collection) << record
        save!
        [record.dup, true]
      end
    end

    def update(collection, id, attrs)
      record = collection_for(collection).find { |r| r["id"] == id }
      raise Error, "#{collection}##{id} not found" unless record

      Schema.validate!(collection, stringify(attrs))
      record.merge!(stringify(attrs), "updated_at" => Continuity.now)
      save!
      record.dup
    end

    private

    def collection_for(name)
      name = name.to_s
      raise ValidationError, "unknown collection #{name}" unless Schema::COLLECTIONS.include?(name)
      @data["collections"][name]
    end

    def normalize(collection, attrs)
      attrs = stringify(attrs)
      Schema.validate!(collection, attrs)
      {
        "id" => SecureRandom.uuid,
        "created_at" => Continuity.now,
        "updated_at" => Continuity.now,
        "metadata" => {}
      }.merge(attrs)
    end

    def stringify(attrs)
      attrs.each_with_object({}) { |(k, v), h| h[k.to_s] = v }
    end

    def load_data
      data = File.exist?(@path) ? JSON.parse(File.read(@path, encoding: "UTF-8")) : { "schema_version" => 0, "collections" => {} }
      from = data["schema_version"] || 0
      MIGRATIONS.keys.sort.each do |version|
        next if version <= from
        MIGRATIONS[version].call(data)
        data["schema_version"] = version
      end
      @data = data
      save! if data["schema_version"] != from
      data
    end

    def save!
      FileUtils.mkdir_p(File.dirname(@path))
      tmp = "#{@path}.tmp"
      File.write(tmp, JSON.pretty_generate(@data))
      File.rename(tmp, @path)
    end
  end
end
