require_relative "continuity_spec_helper"

describe Continuity::ObsidianWriter do
  let(:store) { build_store(@tmpdir) }
  let(:repo) { build_fixture_repo(File.join(@tmpdir, "repo").tap { |d| FileUtils.mkdir_p(d) }) }
  let(:export_path) { File.join(@tmpdir, "vault") }
  let(:writer) { described_class.new(store: store, export_path: export_path) }

  before { Continuity::Backfill.new(store: store, repo_root: repo).run! }

  it "writes daily, project, doctrine, decision, and open-loop notes" do
    writer.export_all!

    expect(File).to exist(File.join(export_path, "Continuity/Daily/#{Time.now.utc.strftime('%Y-%m-%d')}.md"))
    expect(File).to exist(File.join(export_path, "Continuity/Projects/continuity-os.md"))
    expect(File).to exist(File.join(export_path, "Continuity/Doctrine/memory-doctrine.md"))
    expect(File).to exist(File.join(export_path, "Continuity/Decisions/continuity-os-is-quiet-by-default.md"))
    expect(File).to exist(File.join(export_path, "Continuity/Open Loops.md"))
  end

  it "writes curated prose, not raw JSON dumps" do
    writer.export_all!
    Dir.glob(File.join(export_path, "**/*.md")).each do |note|
      content = File.read(note, encoding: "UTF-8")
      expect(content).not_to match(/^\s*[{\[]/), "#{note} looks like a JSON dump"
      expect(content).to start_with("# ")
    end
  end

  it "does not write notes for evidence-free unknown projects" do
    writer.export_all!
    expect(File).not_to exist(File.join(export_path, "Continuity/Projects/mission-os.md"))
  end

  it "surfaces Chris-input loops in the open loops note" do
    writer.export_all!
    content = File.read(File.join(export_path, "Continuity/Open Loops.md"), encoding: "UTF-8")
    expect(content).to include("Transplant Continuity OS")
    expect(content).to include("needs Chris's input")
  end

  it "records the export" do
    writer.export_all!
    export = store.all("obsidian_exports").last
    expect(export["notes_written"]).to be > 0
    expect(export["export_path"]).to eq(export_path)
  end
end
