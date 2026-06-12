require_relative "continuity_spec_helper"

describe Continuity::Reconstruction do
  let(:store) { build_store(@tmpdir) }
  let(:engine) { described_class.new(store: store) }

  before do
    store.insert("events", "project_id" => "p", "event_type" => "shipped",
                           "title" => "Shipped inside window", "occurred_at" => "2026-06-10T12:00:00Z")
    store.insert("events", "project_id" => "q", "event_type" => "blocked",
                           "title" => "Blocked inside window", "occurred_at" => "2026-06-11T09:00:00Z")
    store.insert("events", "project_id" => "r", "event_type" => "shipped",
                           "title" => "Outside window", "occurred_at" => "2026-01-01T00:00:00Z")
    store.insert("decisions", "title" => "In-window decision", "status" => "active",
                              "project" => "p", "made_at" => "2026-06-10T13:00:00Z")
    store.insert("open_loops", "title" => "Loop opened in window", "project" => "p",
                               "status" => "active", "first_seen_at" => "2026-06-11T10:00:00Z")
  end

  it "reconstructs activity within a date range" do
    result = engine.range(from: "2026-06-10", to: "2026-06-11")

    expect(result["projects_touched"]).to contain_exactly("p", "q")
    expect(result["code_changes"].map { |c| c["title"] }).to eq(["Shipped inside window"])
    expect(result["blockers_appeared"]).to eq(["Blocked inside window"])
    expect(result["decisions_made"].map { |d| d["title"] }).to eq(["In-window decision"])
    expect(result["open_loops_created"].map { |l| l["title"] }).to eq(["Loop opened in window"])
  end

  it "excludes activity outside the range" do
    result = engine.range(from: "2026-06-10", to: "2026-06-11")
    expect(result["code_changes"].map { |c| c["title"] }).not_to include("Outside window")
  end

  it "always reports unresolved loops regardless of window" do
    result = engine.range(from: "2020-01-01", to: "2020-01-02")
    expect(result["unresolved"].map { |l| l["title"] }).to include("Loop opened in window")
  end

  it "supports today/yesterday/this_week presets" do
    expect(engine.today).to include("from" => Date.today.to_s)
    expect(engine.yesterday).to include("from" => (Date.today - 1).to_s)
    expect(Date.parse(engine.this_week["from"]).wday).to eq(1) unless Date.today.wday.zero?
  end
end
