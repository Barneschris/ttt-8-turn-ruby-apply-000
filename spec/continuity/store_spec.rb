require_relative "continuity_spec_helper"

describe Continuity::Store do
  let(:store) { build_store(@tmpdir) }

  it "migrates a fresh store to the current schema version with all collections" do
    expect(store.schema_version).to eq(Continuity::Store::SCHEMA_VERSION)
    Continuity::Schema::COLLECTIONS.each do |collection|
      expect(store.count(collection)).to eq(0)
    end
  end

  it "persists records across reloads" do
    store.insert("projects", "name" => "X", "slug" => "x", "status" => "active")
    reloaded = build_store(@tmpdir)
    expect(reloaded.where("projects", slug: "x").size).to eq(1)
  end

  it "upserts idempotently on dedup_key" do
    _, created = store.upsert("projects", { "name" => "X", "slug" => "x", "status" => "active" }, dedup_key: "project:x")
    record, created_again = store.upsert("projects", { "name" => "X2", "slug" => "x", "status" => "paused" }, dedup_key: "project:x")

    expect(created).to be(true)
    expect(created_again).to be(false)
    expect(store.count("projects")).to eq(1)
    expect(record["name"]).to eq("X2")
    expect(record["status"]).to eq("paused")
  end

  it "rejects invalid lifecycle statuses" do
    expect {
      store.insert("decisions", "title" => "bad", "status" => "vibes")
    }.to raise_error(Continuity::ValidationError, /decisions.status/)
  end

  it "rejects unknown collections" do
    expect { store.insert("raw_logs", {}) }.to raise_error(Continuity::ValidationError)
  end

  it "applies pending migrations when loading an older store file" do
    path = File.join(@tmpdir, "old.json")
    File.write(path, JSON.generate("schema_version" => 0, "collections" => {}))
    old = Continuity::Store.new(path: path)
    expect(old.schema_version).to eq(Continuity::Store::SCHEMA_VERSION)
    expect(old.count("doctrines")).to eq(0)
  end
end
