module Continuity
  module Adapters
    # Stub: Mission OS (mission_templates, mission_runs, scheduled_tasks,
    # registered_actions, token_usage) lives in the real ClaudeClaw dashboard
    # database, which does not exist in this repository (see
    # docs/continuity/PLANNING.md, Pass 2). When transplanted, `discover`
    # should check for those tables and `ingest` should map runs/failures to
    # shipped/blocked events and provider usage to agent-activity sources.
    class MissionSystemAdapter < BaseAdapter
      def source_type
        "mission"
      end

      def config_hint
        "Connect to the ClaudeClaw dashboard database and point discover at the mission_* tables."
      end
    end
  end
end
