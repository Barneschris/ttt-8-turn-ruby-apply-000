module Continuity
  module Adapters
    # Stub: Codex chat/session logs are not accessible from this repository.
    # Same connection shape as ClaudeSessionAdapter.
    class CodexSessionAdapter < BaseAdapter
      def source_type
        "codex"
      end

      def config_hint
        "Set CONTINUITY_CODEX_SESSIONS_PATH to a directory of exported Codex session transcripts."
      end

      def discover
        path = ENV["CONTINUITY_CODEX_SESSIONS_PATH"]
        return super unless path && File.directory?(path)

        { available: true, reason: nil, config_hint: nil, path: path }
      end
    end
  end
end
