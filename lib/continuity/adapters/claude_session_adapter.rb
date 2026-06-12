module Continuity
  module Adapters
    # Stub: Claude chat/session logs are not accessible from this repository.
    # When connected, `discover` should locate exported session transcripts
    # (or the dashboard's session table), `ingest` should write one source per
    # session, and `map_to_continuity_events` should run Extraction over
    # session summaries to emit decided/discussed/blocked events.
    class ClaudeSessionAdapter < BaseAdapter
      def source_type
        "claude"
      end

      def config_hint
        "Set CONTINUITY_CLAUDE_SESSIONS_PATH to a directory of exported Claude session transcripts."
      end

      def discover
        path = ENV["CONTINUITY_CLAUDE_SESSIONS_PATH"]
        return super unless path && File.directory?(path)

        { available: true, reason: nil, config_hint: nil, path: path }
      end
    end
  end
end
