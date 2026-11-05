module WritersRoom
  # Parses a markdown story spec and extracts structured data:
  # sections, open questions ([ ] items), TBD placeholders, and characters.
  class SpecAnalyzer
    attr_reader :raw_content

    def initialize(raw_content)
      @raw_content = raw_content.to_s
    end

    # Returns a hash of all extracted data
    def analyze
      {
        sections:       extract_sections,
        open_questions: extract_open_questions,
        tbd_items:      extract_tbd_items,
        characters:     extract_characters,
        summary:        build_summary
      }
    end

    # Top-level sections (## headings)
    def extract_sections
      sections = {}
      current_heading = nil
      current_body    = []

      @raw_content.each_line do |line|
        if line =~ /\A##\s+(.+)/
          sections[current_heading] = current_body.join.strip if current_heading
          current_heading = $1.strip
          current_body    = []
        elsif current_heading
          current_body << line
        end
      end

      sections[current_heading] = current_body.join.strip if current_heading
      sections
    end

    # Markdown task-list items:  - [ ] Something needs developing
    def extract_open_questions
      questions = []
      id = 0

      @raw_content.scan(/^[-*]\s+\[\s+\]\s+(.+)$/) do |match|
        questions << {
          'id'       => (id += 1),
          'text'     => match[0].strip,
          'answered' => false,
          'section'  => section_for_line($~.pre_match)
        }
      end

      questions
    end

    # Inline TBD / [TBD] / [Name TBD] placeholders
    def extract_tbd_items
      tbds = []

      @raw_content.scan(/\[([^\]]*?TBD[^\]]*?)\]/i) do |match|
        tbds << match[0].strip unless match[0].strip.downcase == 'tbd'
      end

      @raw_content.scan(/\bTBD\b/) { tbds << 'TBD (inline)' }

      tbds.uniq
    end

    # Named characters (lines matching "### The Foo" or "**Name**:" patterns)
    def extract_characters
      characters = []

      @raw_content.scan(/^###\s+The\s+(.+)/) do |match|
        characters << match[0].strip
      end

      characters.uniq
    end

    # Short human-readable summary of what the spec covers
    def build_summary
      headings = @raw_content.scan(/^#+\s+(.+)/).flatten.map(&:strip)
      open_q   = extract_open_questions.length
      tbds     = extract_tbd_items.length

      <<~SUMMARY.strip
        Spec contains #{headings.length} sections, #{open_q} open development questions, and #{tbds} TBD placeholders.
        Top-level topics: #{headings.first(6).join(', ')}.
      SUMMARY
    end

    private

    def section_for_line(pre_match_text)
      headings = pre_match_text.scan(/^##\s+(.+)$/).flatten
      headings.last&.strip || 'General'
    end
  end
end
