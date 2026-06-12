require "rspec"
require "tmpdir"
require_relative "../../lib/continuity"

module ContinuitySpecHelpers
  # Fresh store in a temp dir for every example.
  def build_store(dir)
    Continuity::Store.new(path: File.join(dir, "store.json"))
  end

  # Minimal real git repo with a couple of meaningful commits plus an
  # open-loop trail (TODO marker, empty lib file with a spec).
  def build_fixture_repo(dir)
    git = ->(*args) { system("git", "-C", dir, *args, out: File::NULL, err: File::NULL) or raise "git #{args.join(' ')} failed" }
    git.call("init", "-q")
    git.call("config", "user.email", "test@example.com")
    git.call("config", "user.name", "Continuity Test")
    # The remote execution environment enforces commit signing globally;
    # fixture repos must opt out or commits fail.
    git.call("config", "commit.gpgsign", "false")

    FileUtils.mkdir_p(File.join(dir, "lib"))
    FileUtils.mkdir_p(File.join(dir, "spec"))
    File.write(File.join(dir, "lib/widget.rb"), "# TODO: handle nil widgets\nclass Widget; end\n")
    File.write(File.join(dir, "lib/turn.rb"), "")
    File.write(File.join(dir, "spec/turn_spec.rb"), "describe 'turn' do; end\n")
    git.call("add", ".")
    git.call("commit", "-q", "-m", "Add widget parser")

    File.write(File.join(dir, "lib/widget.rb"), "class Widget; def go; end; end\n# TODO: handle nil widgets\n")
    git.call("add", ".")
    git.call("commit", "-q", "-m", "decided: use Widget as source of truth")
    dir
  end

  def around_tmpdir(example)
    Dir.mktmpdir do |dir|
      @tmpdir = dir
      Continuity.reset_config!
      Continuity.data_dir = File.join(dir, ".continuity")
      example.run
    ensure
      Continuity.reset_config!
    end
  end
end

RSpec.configure do |config|
  config.include ContinuitySpecHelpers
  config.around(:each) { |example| around_tmpdir(example) }
end
