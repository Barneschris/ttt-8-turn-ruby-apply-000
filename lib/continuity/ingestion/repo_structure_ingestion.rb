module Continuity
  module Ingestion
    # Walks the repository to (a) gather Project Registry evidence and
    # (b) detect open-loop markers: TODO/FIXME/HACK comments and lib files
    # that have specs but no implementation (a partially-implemented system
    # is an open loop by definition, spec §12).
    class RepoStructureIngestion
      TEXT_EXTENSIONS = %w[.rb .md .txt .yml .yaml .json .erb].freeze
      MARKER = /\b(TODO|FIXME|HACK)\b[:\s]*(.{0,120})/
      # Continuity's own docs talk *about* markers; scanning them would
      # generate self-referential noise loops.
      MARKER_EXCLUDE = %r{\Adocs/continuity/}
      MAX_FILE_BYTES = 256 * 1024

      def initialize(store:, repo_root: Continuity.repo_root)
        @store = store
        @repo_root = repo_root
        @loops = OpenLoopLedger.new(store: store)
      end

      def run(ingestion_run_id:)
        source, = @store.upsert("sources", {
          "source_type" => "docs",
          "source_path" => @repo_root,
          "source_ref" => "repo-structure",
          "source_timestamp" => Continuity.now,
          "ingestion_run_id" => ingestion_run_id,
          "confidence" => Confidence.for(:docs),
          "raw_available" => true,
          "summary" => "Repository structure scan (#{tracked_files.size} tracked files)"
        }, dedup_key: "repo-structure:#{@repo_root}")

        marker_loops = detect_markers(source)
        stub_loops = detect_unimplemented_libs(source)
        { files_scanned: tracked_files.size, open_loops: marker_loops + stub_loops }
      end

      def tracked_files
        @tracked_files ||= IO.popen(["git", "-C", @repo_root, "ls-files"], err: File::NULL, &:read)
                             .to_s.split("\n").reject(&:empty?)
      end

      private

      def detect_markers(source)
        count = 0
        tracked_files.each do |rel|
          path = File.join(@repo_root, rel)
          next if rel.match?(MARKER_EXCLUDE)
          next unless TEXT_EXTENSIONS.include?(File.extname(rel))
          next unless File.file?(path) && File.size(path) < MAX_FILE_BYTES

          File.read(path, encoding: "UTF-8").scrub.scan(MARKER).each do |marker, rest|
            count += 1
            @loops.record(
              title: "#{marker} in #{rel}: #{rest.strip}".strip,
              project: ProjectMapper.project_for(rel),
              status: "active",
              confidence: Confidence.for(:docs),
              reason_open: "#{marker} marker found in source",
              suggested_next_action: "Resolve the #{marker} in #{rel}",
              related_files: [rel],
              source_id: source["id"]
            )
          end
        end
        count
      end

      # An empty lib file with a corresponding spec means promised-but-unbuilt
      # work — exactly the kind of thing that slips through the cracks.
      def detect_unimplemented_libs(source)
        count = 0
        tracked_files.grep(%r{\Alib/.*\.rb\z}).each do |rel|
          path = File.join(@repo_root, rel)
          next unless File.file?(path) && File.read(path, encoding: "UTF-8").scrub.strip.empty?

          spec = "spec/#{File.basename(rel, '.rb')}_spec.rb"
          next unless tracked_files.include?(spec)

          count += 1
          @loops.record(
            title: "Implement #{rel} (spec exists but file is empty)",
            project: ProjectMapper.project_for(rel),
            status: "active",
            confidence: Confidence.for(:git),
            reason_open: "#{spec} exists but #{rel} has no implementation; its tests fail",
            suggested_next_action: "Implement #{rel} until #{spec} passes, or intentionally close this loop",
            related_files: [rel, spec],
            source_id: source["id"]
          )
        end
        count
      end
    end
  end
end
