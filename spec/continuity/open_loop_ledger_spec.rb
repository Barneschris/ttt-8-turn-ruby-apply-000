require_relative "continuity_spec_helper"

describe Continuity::OpenLoopLedger do
  let(:store) { build_store(@tmpdir) }
  let(:ledger) { described_class.new(store: store) }

  it "deduplicates loops by project + normalized title" do
    ledger.record(title: "Fix the Widget!", project: "p")
    ledger.record(title: "fix the widget", project: "p")
    expect(store.count("open_loops")).to eq(1)
  end

  it "keeps first_seen_at stable while refreshing last_seen_at" do
    first = ledger.record(title: "Loop", project: "p")
    sleep 0.01
    second = ledger.record(title: "Loop", project: "p")
    expect(second["first_seen_at"]).to eq(first["first_seen_at"])
  end

  it "marks redetected dormant/resolved loops as resurfacing" do
    loop_record = ledger.record(title: "Loop", project: "p")
    ledger.resolve!(loop_record["id"])
    redetected = ledger.record(title: "Loop", project: "p")
    expect(redetected["status"]).to eq("resurfacing")
  end

  it "keeps intentionally closed loops closed on redetection" do
    loop_record = ledger.record(title: "Loop", project: "p")
    ledger.close_intentionally!(loop_record["id"], reason: "Chris said no")
    redetected = ledger.record(title: "Loop", project: "p")
    expect(redetected["status"]).to eq("intentionally_closed")
  end

  it "ages stale active loops to dormant" do
    loop_record = ledger.record(title: "Old loop", project: "p")
    store.update("open_loops", loop_record["id"], "last_seen_at" => (Time.now.utc - 60 * 86_400).iso8601)
    ledger.age!
    expect(store.find("open_loops", loop_record["id"])["status"]).to eq("dormant")
  end

  it "separates open loops from blockers" do
    ledger.record(title: "Active loop", project: "p")
    ledger.record(title: "Hard blocker", project: "p", status: "blocked")
    expect(ledger.open(project: "p").size).to eq(2)
    expect(ledger.blockers(project: "p").map { |l| l["title"] }).to eq(["Hard blocker"])
  end
end
