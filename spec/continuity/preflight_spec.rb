require_relative "continuity_spec_helper"

describe Continuity::Preflight do
  let(:store) { build_store(@tmpdir) }
  let(:repo) { build_fixture_repo(File.join(@tmpdir, "repo").tap { |d| FileUtils.mkdir_p(d) }) }

  before { Continuity::Backfill.new(store: store, repo_root: repo).run! }

  let(:preflight) { described_class.new(store: store, repo_root: repo) }

  it "returns snapshot, doctrine, decisions, loops, and preferences for a project" do
    result = preflight.run(project: "continuity-os", task: "extend the store", agent: "codex")

    expect(result["project"]["slug"]).to eq("continuity-os")
    expect(result["snapshot"]).to include("project" => "continuity-os")
    expect(result["current_doctrine"].map { |d| d["title"] }).to include("Memory Doctrine")
    expect(result["active_decisions"].map { |d| d["title"] }).to include("Continuity OS is quiet by default")
    expect(result["open_loops"]).not_to be_empty
    expect(result["relevant_preferences"]).not_to be_empty
    expect(result["requested_by"]).to include("agent" => "codex")
  end

  it "warns when the task conflicts with active doctrine" do
    result = preflight.run(project: "continuity-os",
                           task: "Add a Telegram alert when a loop opens")
    expect(result["warnings"].join).to include("telegram alert")
    expect(result["warnings"].join).to include("Memory Doctrine")
  end

  it "warns about blockers and review-flagged decisions" do
    result = preflight.run(project: "listing-intelligence", task: "rework listing stats")
    expect(result["warnings"].join).to include("flagged for review")
  end

  it "warns when the project only has spec-backfilled memory" do
    result = preflight.run(project: "mission-os", task: "add a mission template")
    expect(result["warnings"].join).to include("status: unknown")
  end

  it "warns when touched files overlap unresolved open loops" do
    result = preflight.run(project: "continuity-os", task: "refactor", files: ["lib/continuity.rb"])
    expect(result["warnings"].join).to include("unresolved open loop")
  end

  it "resolves project names as well as slugs" do
    result = preflight.run(project: "Continuity OS")
    expect(result["project"]["slug"]).to eq("continuity-os")
  end

  it "warns on unregistered projects instead of failing" do
    result = preflight.run(project: "brand-new-thing")
    expect(result["project"]).to be_nil
    expect(result["warnings"].join).to include("not in the registry")
  end
end
