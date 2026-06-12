# Continuity OS — ClaudeClaw's quiet operational memory layer.
#
# Canonical memory lives in the embedded store (Continuity::Store), Obsidian
# receives curated notes only, and nothing here notifies anyone. See
# docs/continuity/README.md for the full picture.
require "json"
require "time"
require "securerandom"
require "fileutils"
require "digest"

module Continuity
  Error = Class.new(StandardError)
  ValidationError = Class.new(Error)

  class << self
    attr_writer :repo_root, :data_dir, :obsidian_export_path

    def repo_root
      @repo_root ||= ENV.fetch("CONTINUITY_REPO_ROOT", Dir.pwd)
    end

    def data_dir
      @data_dir ||= ENV.fetch("CONTINUITY_DATA_DIR", File.join(repo_root, ".continuity"))
    end

    # Safe local fallback when no Obsidian vault path is configured.
    def obsidian_export_path
      @obsidian_export_path ||= ENV.fetch("CONTINUITY_OBSIDIAN_PATH", File.join(data_dir, "obsidian-export"))
    end

    def reset_config!
      @repo_root = @data_dir = @obsidian_export_path = nil
    end

    def now
      Time.now.utc.iso8601
    end
  end
end

require_relative "continuity/schema"
require_relative "continuity/confidence"
require_relative "continuity/store"
require_relative "continuity/extraction"
require_relative "continuity/project_mapper"
require_relative "continuity/ingestion/git_ingestion"
require_relative "continuity/ingestion/repo_structure_ingestion"
require_relative "continuity/adapters/base_adapter"
require_relative "continuity/adapters/claude_session_adapter"
require_relative "continuity/adapters/codex_session_adapter"
require_relative "continuity/adapters/hermes_memory_adapter"
require_relative "continuity/adapters/mission_system_adapter"
require_relative "continuity/adapters/brain_vault_adapter"
require_relative "continuity/seeds"
require_relative "continuity/decision_ledger"
require_relative "continuity/open_loop_ledger"
require_relative "continuity/doctrine_engine"
require_relative "continuity/backfill"
require_relative "continuity/preflight"
require_relative "continuity/reconstruction"
require_relative "continuity/obsidian_writer"
require_relative "continuity/api"
