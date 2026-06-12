require_relative "continuity_spec_helper"

describe Continuity::API do
  let(:store) { build_store(@tmpdir) }
  let(:repo) { build_fixture_repo(File.join(@tmpdir, "repo").tap { |d| FileUtils.mkdir_p(d) }) }
  let(:api) { described_class.new(store: store, repo_root: repo) }

  before { api.backfill! }

  it "reports status with counts and the last ingestion run" do
    status = api.status
    expect(status["schema_version"]).to eq(Continuity::Store::SCHEMA_VERSION)
    expect(status["counts"]["doctrines"]).to be > 0
    expect(status["last_ingestion_run"]).to include("status" => "completed")
  end

  it "lists and details projects" do
    expect(api.projects.map { |p| p["slug"] }).to include("continuity-os", "mission-os")
    detail = api.project("continuity-os")
    expect(detail["snapshot"]).to include("project" => "continuity-os")
    expect(detail["doctrines"]).not_to be_empty
  end

  it "filters decisions by status" do
    expect(api.decisions(status: "active")).to all(include("status" => "active"))
  end

  it "exposes open loops, doctrines, and preferences" do
    expect(api.open_loops(project: "continuity-os")).not_to be_empty
    expect(api.doctrines.map { |d| d["title"] }).to include("Memory Doctrine")
    expect(api.preferences.map { |p| p["preference"] }).to include("Avoid notification noise; quiet by default")
  end

  it "reconstructs by single date and by range" do
    by_date = api.reconstruct(date: Time.now.utc.strftime("%Y-%m-%d"))
    expect(by_date["decisions_made"]).not_to be_empty
    by_range = api.reconstruct(from: "2020-01-01", to: "2020-01-02")
    expect(by_range["decisions_made"]).to be_empty
  end

  it "runs preflight end to end" do
    result = api.preflight(project: "continuity-os", task: "send a push notification on every event")
    expect(result["warnings"].join).to include("Memory Doctrine")
  end

  it "exports obsidian notes" do
    written = api.export_obsidian!
    expect(written).not_to be_empty
  end

  it "ranks verified evidence above low-confidence mentions in retrieval" do
    expect(Continuity::Confidence.label(0.95)).to eq("verified")
    expect(Continuity::Confidence.label(0.4)).to eq("mentioned")
    ranked = Continuity::Confidence.rank([
      { "status" => "proposed", "confidence" => 0.99 },
      { "status" => "active", "confidence" => 0.5 }
    ])
    expect(ranked.first["status"]).to eq("active")
  end
end
