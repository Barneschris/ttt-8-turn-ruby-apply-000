module Continuity
  # Curated Obsidian/Vault writer (spec §14). Obsidian is readable executive
  # memory, never a raw log dump: every note here is prose + short lists,
  # no JSON, no event firehose. If no vault path is configured, notes go to
  # the safe local fallback (Continuity.obsidian_export_path).
  class ObsidianWriter
    def initialize(store:, export_path: Continuity.obsidian_export_path)
      @store = store
      @export_path = export_path
      @decisions = DecisionLedger.new(store: store)
      @loops = OpenLoopLedger.new(store: store)
      @doctrines = DoctrineEngine.new(store: store)
    end

    def export_all!
      written = []
      written << daily_note
      written += project_snapshots
      written += doctrine_notes
      written += decision_notes
      written << open_loops_note

      @store.upsert("obsidian_exports", {
        "exported_at" => Continuity.now, "export_path" => @export_path,
        "notes_written" => written.size, "notes" => written.map { |p| relative(p) }
      }, dedup_key: "obsidian-export:#{Continuity.now[0, 10]}")
      written
    end

    private

    def daily_note
      day = Continuity.now[0, 10]
      recon = Reconstruction.new(store: @store).range(from: day, to: day)
      write "Continuity/Daily/#{day}.md", <<~MD
        # Continuity — #{day}

        Internal operational diary. Quiet by design; written for future retrieval, not for alerts.

        ## Projects touched
        #{bullets(recon["projects_touched"], empty: "No project activity recorded today.")}

        ## Decisions
        #{bullets(recon["decisions_made"].map { |d| "#{d["title"]} (#{d["status"]})" }, empty: "No decisions recorded today.")}

        ## Shipped / changed
        #{bullets(recon["code_changes"].map { |c| c["title"] }, empty: "Nothing shipped today.")}

        ## Open loops created
        #{bullets(recon["open_loops_created"].map { |l| l["title"] }, empty: "None.")}

        ## Open loops resolved
        #{bullets(recon["open_loops_resolved"], empty: "None.")}

        ## Doctrine changes
        #{bullets(recon["doctrine_changes"].map { |d| "#{d["title"]} (#{d["status"]})" }, empty: "None.")}

        ## Still unresolved
        #{bullets(recon["unresolved"].first(10).map { |l| "#{l["title"]} (#{l["status"]})" }, empty: "Nothing outstanding.")}
      MD
    end

    def project_snapshots
      @store.all("projects").reject { |p| p["status"] == "unknown" }.map do |project|
        slug = project["slug"]
        snapshot = @store.where("project_snapshots", project: slug).max_by { |s| s["as_of"].to_s } || {}
        write "Continuity/Projects/#{slug}.md", <<~MD
          # #{project["name"]}

          **Status:** #{project["status"]} · **Confidence:** #{Confidence.label(project["confidence"].to_f)}
          **First seen:** #{date_of(project["first_seen_at"])} · **Last touched:** #{date_of(project["last_touched_at"])}

          #{project["summary"]}

          ## Recent work
          #{bullets(Array(snapshot["recent_events"]).map { |e| "#{e["title"]} (#{e["type"]})" }, empty: "No recent recorded work.")}

          ## Active decisions
          #{bullets(Array(snapshot["active_decisions"]), empty: "None recorded.")}

          ## Doctrine in force
          #{bullets(Array(snapshot["doctrines"]), empty: "None recorded.")}

          ## Open loops
          #{bullets(Array(snapshot["open_loops"]), empty: "None.")}

          ## Blockers
          #{bullets(Array(snapshot["blockers"]), empty: "None.")}
        MD
      end
    end

    def doctrine_notes
      @doctrines.active.map do |doctrine|
        write "Continuity/Doctrine/#{slugify(doctrine["title"])}.md", <<~MD
          # #{doctrine["title"]}

          **Status:** #{doctrine["status"]} · **Type:** #{doctrine["doctrine_type"]} · **Confidence:** #{Confidence.label(doctrine["confidence"].to_f)}
          **Last reviewed:** #{date_of(doctrine["updated_at"])}

          #{doctrine["statement"]}

          ## Rationale
          #{doctrine["rationale"] || "Not recorded."}

          ## Principles
          #{bullets(Array(doctrine["principles"]), empty: "None recorded.")}

          ## Enforcement
          #{doctrine["enforcement_notes"] || "None recorded."}

          ## Evidence
          #{bullets(Array(doctrine["source_evidence"]), empty: "None recorded.")}
        MD
      end
    end

    def decision_notes
      @decisions.active.map do |decision|
        write "Continuity/Decisions/#{slugify(decision["title"])}.md", <<~MD
          # #{decision["title"]}

          **Status:** #{decision["status"]} · **Project:** #{decision["project"]} · **Confidence:** #{Confidence.label(decision["confidence"].to_f)}
          **Made:** #{date_of(decision["made_at"])}#{decision["review_needed"] ? " · ⚠ flagged for review" : ""}

          #{decision["decision"]}

          ## Rationale
          #{decision["rationale"] || "Not recorded."}

          ## Impact
          #{decision["impact"] || "Not recorded."}
        MD
      end
    end

    def open_loops_note
      by_status = @loops.by_status
      sections = %w[blocked active resurfacing dormant lost].map do |status|
        items = Array(by_status[status]).map do |l|
          extra = l["chris_input_required"] ? " — needs Chris's input" : ""
          "#{l["title"]}#{extra}"
        end
        "## #{status.capitalize}\n#{bullets(items, empty: "None.")}"
      end
      write "Continuity/Open Loops.md", <<~MD
        # Open Loops

        Unfinished work across all projects, surfaced on demand only.

        #{sections.join("\n\n")}
      MD
    end

    def write(relative_path, content)
      path = File.join(@export_path, relative_path)
      FileUtils.mkdir_p(File.dirname(path))
      File.write(path, content)
      path
    end

    def bullets(items, empty:)
      items = Array(items).reject { |i| i.to_s.strip.empty? }
      items.empty? ? "_#{empty}_" : items.map { |i| "- #{i}" }.join("\n")
    end

    def date_of(timestamp)
      timestamp.to_s[0, 10].then { |d| d.empty? ? "unknown" : d }
    end

    def slugify(text)
      text.downcase.gsub(/[^a-z0-9]+/, "-").gsub(/\A-|-\z/, "")
    end

    def relative(path)
      path.sub("#{@export_path}/", "")
    end
  end
end
