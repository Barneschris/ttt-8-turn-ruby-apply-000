module Continuity
  module Adapters
    # Shared seam for every external memory source (Claude/Codex/Hermes
    # sessions, Mission OS, Brain/Vault). V1 ships these as documented stubs:
    # `discover` reports whether the source is reachable from this
    # environment; the rest of the contract is ready for the real ClaudeClaw
    # integrations to fill in.
    #
    # Contract:
    #   discover                 -> { available:, reason:, config_hint: }
    #   ingest(ingestion_run_id:) -> { available:, ingested: } (writes sources)
    #   summarize                -> short human-readable status string
    #   map_to_continuity_events(raw) -> array of event attribute hashes
    class BaseAdapter
      def initialize(store:)
        @store = store
      end

      def name
        self.class.name.split("::").last
      end

      def source_type
        raise NotImplementedError
      end

      def discover
        { available: false,
          reason: "#{name} is not connected in this environment",
          config_hint: config_hint }
      end

      def ingest(ingestion_run_id:)
        info = discover
        return { available: false, ingested: 0, reason: info[:reason] } unless info[:available]

        raise NotImplementedError, "#{name}#ingest must be implemented when the source is connected"
      end

      def summarize
        info = discover
        info[:available] ? "#{name}: connected" : "#{name}: not connected (#{info[:reason]})"
      end

      def map_to_continuity_events(_raw)
        raise NotImplementedError, "#{name}#map_to_continuity_events must be implemented when the source is connected"
      end

      def config_hint
        "See docs/continuity/README.md for how to connect this adapter."
      end
    end
  end
end
