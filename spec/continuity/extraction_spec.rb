require_relative "continuity_spec_helper"

describe Continuity::Extraction do
  it "classifies decisions" do
    expect(described_class.types("We decided to use Postgres as the source of truth")).to include(:decision)
  end

  it "classifies blockers" do
    expect(described_class.types("Deploy is blocked, tests are failing")).to include(:blocker)
  end

  it "classifies open loops" do
    expect(described_class.types("TODO: follow-up on the tagging work")).to include(:open_loop)
  end

  it "classifies preferences and doctrine candidates" do
    types = described_class.types("Always prefer the Liquid Glass design language; avoid dark buttons")
    expect(types).to include(:preference)
    expect(types).to include(:doctrine_candidate)
  end

  it "returns nothing for empty text" do
    expect(described_class.classify(nil)).to eq([])
    expect(described_class.classify("   ")).to eq([])
  end

  it "maps commit messages to event types with decision taking precedence" do
    expect(described_class.event_type_for_commit("decided: adopt widget API")).to eq("decided")
    expect(described_class.event_type_for_commit("Add widget parser")).to eq("shipped")
    expect(described_class.event_type_for_commit("tweak whitespace")).to eq("changed")
  end
end
