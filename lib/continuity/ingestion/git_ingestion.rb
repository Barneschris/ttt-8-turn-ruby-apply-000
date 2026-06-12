module Continuity
  module Ingestion
    # Git is the highest-confidence memory source: commits are evidence of
    # work that actually happened. Each commit becomes a continuity source
    # plus a continuity event, deduplicated by SHA so re-ingestion is safe.
    class GitIngestion
      FIELD_SEP = "\x1f"
      RECORD_SEP = "\x1e"

      def initialize(store:, repo_root: Continuity.repo_root, limit: 200)
        @store = store
        @repo_root = repo_root
        @limit = limit
      end

      def available?
        File.directory?(File.join(@repo_root, ".git"))
      end

      def run(ingestion_run_id:)
        return { available: false, ingested: 0 } unless available?

        created = 0
        commits.each do |commit|
          source, source_created = @store.upsert("sources", {
            "source_type" => "git",
            "source_path" => @repo_root,
            "source_ref" => commit[:sha],
            "source_timestamp" => commit[:date],
            "ingestion_run_id" => ingestion_run_id,
            "confidence" => Confidence.for(:git),
            "raw_available" => true,
            "summary" => commit[:subject]
          }, dedup_key: "git:#{commit[:sha]}")

          project = ProjectMapper.project_for_files(commit[:files])
          @store.upsert("events", {
            "project_id" => project,
            "event_type" => Extraction.event_type_for_commit(commit[:subject]),
            "title" => commit[:subject],
            "summary" => "Commit #{commit[:sha][0, 10]} by #{commit[:author]}",
            "occurred_at" => commit[:date],
            "source_id" => source["id"],
            "confidence" => Confidence.for(:git),
            "related_files" => commit[:files],
            "related_commits" => [commit[:sha]],
            "metadata" => { "branch" => current_branch, "author" => commit[:author] }
          }, dedup_key: "git-event:#{commit[:sha]}")

          created += 1 if source_created
        end

        { available: true, commits_seen: commits.size, ingested: created }
      end

      def commits
        @commits ||= begin
          format = "#{RECORD_SEP}%H#{FIELD_SEP}%an#{FIELD_SEP}%aI#{FIELD_SEP}%s"
          out = git("log", "--pretty=format:#{format}", "--name-only", "-n", @limit.to_s)
          out.split(RECORD_SEP).filter_map do |chunk|
            lines = chunk.strip.split("\n")
            next if lines.empty?

            sha, author, date, subject = lines.shift.split(FIELD_SEP)
            next unless sha && !sha.empty?

            { sha: sha, author: author, date: date, subject: subject.to_s,
              files: lines.map(&:strip).reject(&:empty?) }
          end
        end
      end

      def current_branch
        @current_branch ||= git("rev-parse", "--abbrev-ref", "HEAD").strip
      end

      private

      def git(*args)
        IO.popen(["git", "-C", @repo_root, *args], err: File::NULL, &:read) || ""
      end
    end
  end
end
