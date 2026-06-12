module Continuity
  # Maps file paths to project slugs. Rules for projects that have real
  # evidence in this repository live here; ClaudeClaw projects named only in
  # the v3 spec are registered by Seeds with status "unknown" and no paths.
  module ProjectMapper
    RULES = [
      [%r{\A(lib/continuity|spec/continuity|bin/continuity|docs/continuity)}, "continuity-os"],
      [%r{\A(lib/turn|spec/turn|spec/spec_helper|bin/turn|README)}, "tic-tac-toe-turn"],
      [%r{\A(Gemfile|\.gitignore|\.learn|\.rspec|LICENSE|CONTRIBUTING)}, "repo-infrastructure"]
    ].freeze

    FALLBACK = "repo-infrastructure".freeze

    def self.project_for(path)
      RULES.each { |pattern, slug| return slug if path&.match?(pattern) }
      FALLBACK
    end

    # Dominant project for a set of changed files.
    def self.project_for_files(paths)
      return FALLBACK if paths.nil? || paths.empty?

      paths.map { |p| project_for(p) }.tally.max_by { |_, n| n }.first
    end
  end
end
