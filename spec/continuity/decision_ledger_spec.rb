require_relative "continuity_spec_helper"

describe Continuity::DecisionLedger do
  let(:store) { build_store(@tmpdir) }
  let(:ledger) { described_class.new(store: store) }

  it "records decisions as proposed by default, not active doctrine" do
    decision = ledger.record(title: "Maybe add X", decision: "Maybe we should add X", project: "p")
    expect(decision["status"]).to eq("proposed")
    expect(ledger.active(project: "p")).to be_empty
  end

  it "promotes accepted decisions to active with explicit-acceptance confidence" do
    decision = ledger.record(title: "Use X", decision: "Use X", project: "p")
    accepted = ledger.accept!(decision["id"])
    expect(accepted["status"]).to eq("active")
    expect(accepted["confidence"]).to eq(0.95)
  end

  it "supersedes: new decision active, old preserved with links" do
    old_decision = ledger.record(title: "Use X", decision: "Use X", project: "p", status: "active")
    new_decision = ledger.record(title: "Use Y", decision: "Use Y instead of X", project: "p")
    ledger.supersede!(old_decision["id"], new_decision["id"])

    old_reloaded = store.find("decisions", old_decision["id"])
    new_reloaded = store.find("decisions", new_decision["id"])
    expect(old_reloaded["status"]).to eq("superseded")
    expect(old_reloaded["superseded_by"]).to eq(new_decision["id"])
    expect(new_reloaded["status"]).to eq("active")
    expect(new_reloaded["supersedes"]).to eq(old_decision["id"])
    expect(ledger.active(project: "p").map { |d| d["title"] }).to eq(["Use Y"])
    expect(ledger.superseded(project: "p").map { |d| d["title"] }).to eq(["Use X"])
  end

  it "ranks active high-confidence decisions above low-confidence proposals" do
    ledger.record(title: "Old idea", decision: "x", project: "p", status: "proposed", confidence: 0.3)
    ledger.record(title: "Settled", decision: "y", project: "p", status: "active", confidence: 0.95)
    expect(ledger.all(project: "p").first["title"]).to eq("Settled")
  end

  it "deduplicates by project + title" do
    ledger.record(title: "Use X", decision: "v1", project: "p")
    ledger.record(title: "Use X", decision: "v2", project: "p")
    expect(store.count("decisions")).to eq(1)
    expect(store.all("decisions").first["decision"]).to eq("v2")
  end
end
