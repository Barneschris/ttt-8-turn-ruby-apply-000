module Continuity
  # Workday Reconstruction Engine (spec §16). An internal continuity
  # artifact, never a notification: it answers "what actually happened
  # between these dates" across every ingested surface.
  class Reconstruction
    def initialize(store:)
      @store = store
    end

    def today
      day = Date.today
      range(from: day.to_s, to: day.to_s)
    end

    def yesterday
      day = Date.today - 1
      range(from: day.to_s, to: day.to_s)
    end

    def this_week
      today_date = Date.today
      monday = today_date - ((today_date.wday - 1) % 7)
      range(from: monday.to_s, to: today_date.to_s)
    end

    def range(from:, to:)
      window_start = Time.parse("#{from}T00:00:00Z")
      window_end = Time.parse("#{to}T23:59:59Z")

      events = in_window(@store.all("events"), "occurred_at", window_start, window_end)
      decisions = in_window(@store.all("decisions"), "made_at", window_start, window_end)
      loops = @store.all("open_loops")
      loops_opened = in_window(loops, "first_seen_at", window_start, window_end)
      loops_resolved = loops.select { |l| %w[resolved intentionally_closed].include?(l["status"]) }
                            .then { |l| in_window(l, "updated_at", window_start, window_end) }
      doctrine_changes = in_window(@store.all("doctrines"), "updated_at", window_start, window_end)
      preferences = in_window(@store.all("preferences"), "first_seen_at", window_start, window_end)

      {
        "from" => from, "to" => to,
        "projects_touched" => events.map { |e| e["project_id"] }.compact.uniq,
        "decisions_made" => decisions.map { |d| summary_of(d, "title", "status") },
        "code_changes" => events.select { |e| %w[shipped changed].include?(e["event_type"]) }
                                .map { |e| summary_of(e, "title", "event_type") },
        "blockers_appeared" => events.select { |e| e["event_type"] == "blocked" }.map { |e| e["title"] },
        "open_loops_created" => loops_opened.map { |l| summary_of(l, "title", "status") },
        "open_loops_resolved" => loops_resolved.map { |l| l["title"] },
        "doctrine_changes" => doctrine_changes.map { |d| summary_of(d, "title", "status") },
        "preferences_learned" => preferences.map { |p| p["preference"] },
        "unresolved" => loops.select { |l| %w[active blocked resurfacing].include?(l["status"]) }
                             .map { |l| summary_of(l, "title", "status") }
      }
    end

    private

    def in_window(records, field, window_start, window_end)
      records.select do |r|
        time = Time.parse(r[field].to_s) rescue nil
        time && time >= window_start && time <= window_end
      end
    end

    def summary_of(record, *fields)
      fields.to_h { |f| [f, record[f]] }
    end
  end
end
