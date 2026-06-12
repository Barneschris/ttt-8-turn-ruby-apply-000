require_relative "continuity_spec_helper"

describe Continuity::DoctrineEngine do
  let(:store) { build_store(@tmpdir) }
  let(:engine) { described_class.new(store: store) }

  it "keeps single-evidence candidates emerging, never active" do
    doctrine = engine.record(title: "Maybe glass", project: "ui", doctrine_type: "ui",
                             statement: "maybe we should use glass", source_evidence: ["one note"])
    expect(doctrine["status"]).to eq("emerging")
    expect(engine.active(project: "ui")).to be_empty
  end

  it "promotes to accepted on repeated evidence" do
    engine.record(title: "Glass", project: "ui", doctrine_type: "ui",
                  statement: "glass everywhere", source_evidence: ["note 1"])
    doctrine = engine.record(title: "Glass", project: "ui", doctrine_type: "ui",
                             statement: "glass everywhere", source_evidence: ["commit 2"])
    expect(doctrine["status"]).to eq("accepted")
    expect(doctrine["source_evidence"]).to contain_exactly("note 1", "commit 2")
    expect(doctrine["confidence"]).to be >= 0.85
  end

  it "promotes straight to active on explicit acceptance" do
    doctrine = engine.record(title: "Quiet", project: "all", doctrine_type: "memory",
                             statement: "quiet by default", explicit_acceptance: true)
    expect(doctrine["status"]).to eq("active")
    expect(doctrine["confidence"]).to eq(0.95)
  end

  it "supersedes doctrine while preserving history" do
    old_doctrine = engine.record(title: "Dark UI", project: "ui", doctrine_type: "ui",
                                 statement: "dark", explicit_acceptance: true)
    new_doctrine = engine.record(title: "Light Glass UI", project: "ui", doctrine_type: "ui",
                                 statement: "light glass", explicit_acceptance: true)
    engine.supersede!(old_doctrine["id"], new_doctrine["id"])

    expect(store.find("doctrines", old_doctrine["id"])["status"]).to eq("superseded")
    expect(engine.active(project: "ui").map { |d| d["title"] }).to eq(["Light Glass UI"])
  end

  it "flags task text that conflicts with active doctrine" do
    engine.record(title: "UI Doctrine", project: "all", doctrine_type: "ui",
                  statement: "Light-first Liquid Glass", explicit_acceptance: true,
                  conflict_terms: ["dark theme", "black button"])
    conflicts = engine.conflicts_for("Add a dark theme toggle to settings", project: "dashboard")
    expect(conflicts.size).to eq(1)
    expect(conflicts.first[:warning]).to include("dark theme")
    expect(engine.conflicts_for("Add a search box")).to be_empty
  end
end
