require_relative "continuity_spec_helper"

describe Continuity::Ingestion::GitIngestion do
  let(:store) { build_store(@tmpdir) }
  let(:repo) { build_fixture_repo(File.join(@tmpdir, "repo").tap { |d| FileUtils.mkdir_p(d) }) }

  it "ingests commits as high-confidence sources and events" do
    result = described_class.new(store: store, repo_root: repo).run(ingestion_run_id: "run-1")

    expect(result[:available]).to be(true)
    expect(store.count("sources")).to eq(2)
    expect(store.count("events")).to eq(2)
    expect(store.all("sources")).to all(include("source_type" => "git", "confidence" => 0.95))
  end

  it "classifies commit messages into event types" do
    described_class.new(store: store, repo_root: repo).run(ingestion_run_id: "run-1")
    types = store.all("events").map { |e| e["event_type"] }
    expect(types).to contain_exactly("shipped", "decided")
  end

  it "records changed files and commit shas on events" do
    described_class.new(store: store, repo_root: repo).run(ingestion_run_id: "run-1")
    event = store.all("events").find { |e| e["event_type"] == "shipped" }
    expect(event["related_files"]).to include("lib/widget.rb")
    expect(event["related_commits"].first).to match(/\A[0-9a-f]{40}\z/)
  end

  it "is idempotent across reruns" do
    ingestion = described_class.new(store: store, repo_root: repo)
    ingestion.run(ingestion_run_id: "run-1")
    described_class.new(store: store, repo_root: repo).run(ingestion_run_id: "run-2")

    expect(store.count("sources")).to eq(2)
    expect(store.count("events")).to eq(2)
  end

  it "reports unavailable outside a git repository" do
    bare = File.join(@tmpdir, "not-a-repo")
    FileUtils.mkdir_p(bare)
    expect(described_class.new(store: store, repo_root: bare).run(ingestion_run_id: "x")).to include(available: false)
  end
end
