module Continuity
  module Adapters
    # Stub: Brain records and the Vault/Obsidian integration live in the real
    # ClaudeClaw environment. When connected, ingest *curated summaries and
    # references only* — never raw-dump the vault. Obsidian remains the
    # human-readable layer; this adapter reads it as evidence (confidence
    # band 0.5–0.75), it never treats it as the canonical database.
    class BrainVaultAdapter < BaseAdapter
      def source_type
        "brain"
      end

      def config_hint
        "Set CONTINUITY_VAULT_PATH to the Obsidian vault root to ingest curated note summaries."
      end

      def discover
        path = ENV["CONTINUITY_VAULT_PATH"]
        return super unless path && File.directory?(path)

        { available: true, reason: nil, config_hint: nil, path: path }
      end
    end
  end
end
