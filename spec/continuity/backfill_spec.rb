require_relative "continuity_spec_helper"

describe Continuity::Backfill do
  let(:store) { build_store(@tmpdir) }
  let(:repo) { build_fixture_repo(File.join(@tmpdir, "repo").tap { |d| FileUtils.mkdir_p(d) }) }
  let(:backfill) { described_class.new(store: store, repo_root: repo) }

  it "completes a full run and records it" do
    run = backfill.run!
    expect(run["status"]).to eq("completed")
    expect(run["steps"].map { |s| s["status"] }).to all(eq("ok"))
    expect(run["counts"]["doctrines"]).to eq(Continuity::Seeds::DOCTRINES.size)
  end

  it "is idempotent: running twice does not duplicate memory" do
    backfill.run!
    first = %w[sources events projects decisions doctrines open_loops preferences].to_h { |c| [c, store.count(c)] }
    described_class.new(store: store, repo_root: repo).run!
    second = first.keys.to_h { |c| [c, store.count(c)] }

    expect(second).to eq(first)
    expect(store.count("ingestion_runs")).to eq(2) # runs themselves are history
  end

  it "seeds the foundational doctrines as active with documented confidence" do
    backfill.run!
    doctrines = store.all("doctrines")
    expect(doctrines.map { |d| d["title"] }).to include("Memory Doctrine", "ClaudeClaw UI Doctrine")
    expect(doctrines).to all(include("status" => "active"))
    expect(doctrines.map { |d| d["confidence"] }).to all(be >= 0.85)
  end

  it "registers spec-named ClaudeClaw projects as unknown, local projects with evidence" do
    backfill.run!
    projects = store.all("projects")
    mission = projects.find { |p| p["slug"] == "mission-os" }
    continuity = projects.find { |p| p["slug"] == "continuity-os" }

    expect(mission["status"]).to eq("unknown")
    expect(mission["confidence"]).to eq(0.5)
    expect(continuity["status"]).to eq("active")
  end

  it "records blocked open loops for every unconnected adapter" do
    backfill.run!
    titles = store.where("open_loops", status: "blocked").map { |l| l["title"] }
    %w[ClaudeSessionAdapter CodexSessionAdapter HermesMemoryAdapter MissionSystemAdapter BrainVaultAdapter].each do |adapter|
      expect(titles).to include("Connect #{adapter} to Continuity OS")
    end
  end

  it "detects repo open loops: TODO markers and empty-but-spec'd lib files" do
    backfill.run!
    titles = store.all("open_loops").map { |l| l["title"] }
    expect(titles.grep(/TODO in lib\/widget.rb/)).not_to be_empty
    expect(titles).to include("Implement lib/turn.rb (spec exists but file is empty)")
  end

  it "records the repo-mismatch transplant loop as needing Chris's input" do
    backfill.run!
    transplant = store.all("open_loops").find { |l| l["title"].include?("Transplant Continuity OS") }
    expect(transplant["status"]).to eq("blocked")
    expect(transplant["chris_input_required"]).to be(true)
  end

  it "writes one snapshot per project per day" do
    backfill.run!
    backfill_again = described_class.new(store: store, repo_root: repo)
    backfill_again.run!
    expect(store.count("project_snapshots")).to eq(store.count("projects"))
  end
end
