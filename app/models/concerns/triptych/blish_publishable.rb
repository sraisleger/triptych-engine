module Triptych
  module BlishPublishable
    extend ActiveSupport::Concern

    included do
      has_many :blish_publications, as: :publishable, class_name: "Blish::Publication", dependent: :nullify

      def published_to_blish?
        blish_publications.exists?
      end

      def blish_publication
        blish_publications.first
      end
    end

    def publish_to_blish
      dir = blish_export_dir
      FileUtils.mkdir_p(dir)

      edl_content = build_edl_narrative
      File.write(dir.join("edl.md"), edl_content)

      manifest = <<~MANIFEST
        ---
        title: "Triptych Cut ##{id}"
        slug: triptych-cut-#{id}
        type: transcript
        structure: markdown
        source: triptych
        cut_id: #{id}
        session_id: #{session_id}
        ---

        # Triptych Cut ##{id}

        - edl.md
      MANIFEST
      File.write(dir.join("manifest.md"), manifest)

      Blish::Publication.create!(
        source_identifier: "triptych-cut-#{id}",
        namespace: "triptych",
        publishable: self,
        metadata: {
          book_slug: "triptych-cut-#{id}",
          page_title: "Cut ##{id} — #{slug}",
          cut_id: id,
          session_id: session_id,
          export_dir: dir.to_s
        },
        published_at: Time.current
      )

      { success: true, export_dir: dir.to_s }
    rescue => e
      Rails.logger.error "[Triptych::BlishPublishable] Publish failed for cut ##{id}: #{e.message}"
      { success: false, error: e.message }
    end

    def blish_export_dir
      base = defined?(Rails) ? Rails.root.join("ports", "import") : Pathname.new("./ports/import")
      base.join("triptych-cut-#{id}")
    end

    private

    def build_edl_narrative
      lines = []
      lines << "# Cut ##{id} — #{slug}"
      lines << ""
      lines << "Session: ##{session_id}"
      lines << "Duration: #{format_dur(duration_seconds)}"
      lines << "Seams: #{seam_count}"
      lines << "State: #{render_state}"
      lines << ""
      lines << "## Edit Decision List"
      lines << ""

      cut_events.ordered.each do |event|
        case event.kind
        when "seam"
          take_title = event.take&.work&.title || "Unknown"
          lines << "### Seam ##{event.seam_id} — #{take_title}"
          lines << "Time: #{format_time(event.cut_time)} | Section: §#{event.section_position}"
          lines << ""
        when "segment"
          take_title = event.take&.work&.title || "Unknown"
          lines << "- Segment: #{take_title} §#{event.section_position} @ #{format_time(event.cut_time)}"
        when "feedback"
          action = event.payload&.dig("action") || event.payload&.dig(:action) || "unknown"
          lines << "- Feedback: #{action} @ #{format_time(event.cut_time)}"
        end
      end

      lines.join("\n")
    end

    def format_dur(seconds)
      return "—" unless seconds && seconds > 0
      m = (seconds / 60).to_i
      s = (seconds % 60).round
      "#{m}:#{s.to_s.rjust(2, '0')}"
    end

    def format_time(seconds)
      return "—" unless seconds
      m = (seconds / 60).to_i
      s = (seconds % 60).round(2)
      "#{m}:#{s.to_s.rjust(5, '0')}"
    end
  end
end
