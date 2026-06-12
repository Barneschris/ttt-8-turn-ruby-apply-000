module Continuity
  # Deterministic rule-based extraction for V1 (spec §8). An AI-provider
  # extractor can implement the same `classify(text)` contract later; V1
  # stays deterministic so it is testable and predictable.
  module Extraction
    RULES = {
      decision: /\b(decided|decision|accepted|agreed|we will use|use \S+ as|source of truth|canonical|instead of)\b/i,
      blocker: /\b(blocked|blocking|failing|broken|cannot|can't|won'?t work|not working)\b/i,
      open_loop: /\b(todo|fixme|hack\b|follow[- ]up|next step|unfinished|incomplete|wip|pending|needs)\b/i,
      deferred: /\b(defer(red)?|postpone(d)?|later|backlog(ged)?|punt(ed)?)\b/i,
      shipped: /\b(add(s|ed)?|implement(s|ed)?|ship(s|ped)?|creat(e|es|ed)|fix(es|ed)?|merg(e|es|ed)|releas(e|es|ed)|build(s|t)?)\b/i,
      risk: /\b(risk|fragile|danger(ous)?|tech(nical)? debt|caution|deprecated)\b/i,
      preference: /\b(prefer(s|red)?|avoid|always|never|don'?t want|should not|quiet by default)\b/i,
      question: /\?\s*\z|\b(open question|unclear|unknown|tbd)\b/i,
      doctrine_candidate: /\b(doctrine|philosophy|principle|design language|policy|parity)\b/i
    }.freeze

    # Returns e.g. [{ type: :decision, matched: "decided" }, ...]
    def self.classify(text)
      return [] if text.nil? || text.strip.empty?

      RULES.filter_map do |type, pattern|
        match = text.match(pattern)
        { type: type, matched: match[0] } if match
      end
    end

    def self.types(text)
      classify(text).map { |c| c[:type] }
    end

    # Best single event_type for a git commit message.
    def self.event_type_for_commit(message)
      found = types(message)
      return "decided"  if found.include?(:decision)
      return "blocked"  if found.include?(:blocker)
      return "deferred" if found.include?(:deferred)
      return "shipped"  if found.include?(:shipped)
      "changed"
    end
  end
end
