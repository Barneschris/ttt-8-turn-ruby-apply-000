module Continuity
  module Adapters
    # Stub: Hermes agent memory is not accessible from this repository.
    # When connected, ingest Hermes run records as mission-style sources and
    # map run outcomes to shipped/blocked events.
    class HermesMemoryAdapter < BaseAdapter
      def source_type
        "hermes"
      end

      def config_hint
        "Set CONTINUITY_HERMES_MEMORY_PATH to the Hermes memory export location."
      end

      def discover
        path = ENV["CONTINUITY_HERMES_MEMORY_PATH"]
        return super unless path && File.exist?(path)

        { available: true, reason: nil, config_hint: nil, path: path }
      end
    end
  end
end
