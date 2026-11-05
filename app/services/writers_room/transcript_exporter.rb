module WritersRoom
	class TranscriptExporter
		attr_reader :scene, :format
		
		FORMATS = %w[markdown html plain].freeze
		
		def initialize(scene, format: :markdown)
			@scene = scene
			@format = format.to_sym
			validate_format!
		end
		
		def export
			case format
			when :markdown
				export_markdown
			when :html
				export_html
			when :plain
				export_plain
			else
				raise ArgumentError, "Unsupported format: #{format}"
			end
		end
		
		def filename
			sanitized_name = scene.name.parameterize
			timestamp = scene.completed_at&.strftime('%Y%m%d_%H%M%S') || Time.current.strftime('%Y%m%d_%H%M%S')
			"#{sanitized_name}_#{timestamp}.#{file_extension}"
		end
		
		def file_extension
			case format
			when :markdown then 'md'
			when :html then 'html'
			when :plain then 'txt'
			end
		end
		
		private
		
		def validate_format!
			unless FORMATS.include?(format.to_s)
				raise ArgumentError, "Format must be one of: #{FORMATS.join(', ')}"
			end
		end
		
		# Markdown export (default, most readable)
		def export_markdown
			output = []
			
			# Header
			output << "# #{scene.name}"
			output << ""
			output << metadata_section
			output << ""
			output << "---"
			output << ""
			
			# Transcript
			if scene.transcript.present?
				output << scene.transcript
			else
				output << "_No transcript available_"
			end
			
			# Footer
			output << ""
			output << "---"
			output << ""
			output << footer_section
			
			output.join("\n")
		end
		
		# HTML export (for web viewing)
		def export_html
			<<~HTML
				<!DOCTYPE html>
				<html>
				<head>
					<meta charset="UTF-8">
					<title>#{escape_html(scene.name)}</title>
					<style>
						body {
							font-family: 'Georgia', serif;
							max-width: 800px;
							margin: 40px auto;
							padding: 20px;
							line-height: 1.6;
							color: #333;
						}
						h1 {
							font-size: 2em;
							margin-bottom: 0.5em;
							border-bottom: 2px solid #333;
							padding-bottom: 0.3em;
						}
						.metadata {
							background: #f5f5f5;
							padding: 15px;
							border-left: 4px solid #333;
							margin: 20px 0;
							font-size: 0.9em;
						}
						.metadata dt {
							font-weight: bold;
							display: inline-block;
							width: 120px;
						}
						.metadata dd {
							display: inline;
							margin: 0;
						}
						.metadata dd:after {
							content: "";
							display: block;
							margin-bottom: 8px;
						}
						.transcript {
							margin: 30px 0;
						}
						.dialog {
							margin: 15px 0;
						}
						.character {
							font-weight: bold;
							text-transform: uppercase;
							margin-right: 8px;
						}
						.direction {
							font-style: italic;
							color: #666;
							margin: 10px 0;
						}
						.footer {
							margin-top: 40px;
							padding-top: 20px;
							border-top: 1px solid #ccc;
							font-size: 0.85em;
							color: #666;
						}
					</style>
				</head>
				<body>
					<h1>#{escape_html(scene.name)}</h1>
					
					<div class="metadata">
						#{html_metadata}
					</div>
					
					<div class="transcript">
						#{html_transcript}
					</div>
					
					<div class="footer">
						#{html_footer}
					</div>
				</body>
				</html>
			HTML
		end
		
		# Plain text export (simple, copyable)
		def export_plain
			output = []
			
			output << "=" * 60
			output << scene.name.upcase.center(60)
			output << "=" * 60
			output << ""
			
			# Metadata
			output << "Project: #{scene.project.title}"
			output << "Status: #{scene.status}"
			output << "Characters: #{scene.characters.map(&:name).join(', ')}"
			output << "Location: #{scene.location}" if scene.location.present?
			if scene.completed_at
				output << "Completed: #{scene.completed_at.strftime('%Y-%m-%d %H:%M')}"
				output << "Duration: #{scene.duration.round(2)}s" if scene.duration
			end
			output << ""
			output << "-" * 60
			output << ""
			
			# Transcript (plain version)
			if scene.transcript.present?
				# Strip markdown formatting
				plain_transcript = scene.transcript
					.gsub(/\*\*([^*]+)\*\*/, '\1')  # Remove bold
					.gsub(/\*([^*]+)\*/, '\1')      # Remove italics
					.gsub(/^\#{1,6}\s+/, '')         # Remove headers
				
				output << plain_transcript
			else
				output << "No transcript available"
			end
			
			output << ""
			output << "-" * 60
			output << "Generated: #{Time.current.strftime('%Y-%m-%d %H:%M:%S')}"
			output << "=" * 60
			
			output.join("\n")
		end
		
		# Helper methods
		
		def metadata_section
			lines = []
			lines << "**Project:** #{scene.project.title}"
			lines << "**Status:** #{scene.status.capitalize}"
			lines << "**Characters:** #{scene.characters.map(&:name).join(', ')}"
			lines << "**Location:** #{scene.location}" if scene.location.present?
			
			if scene.completed_at
				lines << "**Completed:** #{scene.completed_at.strftime('%B %d, %Y at %I:%M %p')}"
				lines << "**Duration:** #{scene.duration.round(2)} seconds" if scene.duration
			end
			
			if scene.setup.present?
				lines << ""
				lines << "**Setup:**"
				lines << scene.setup
			end
			
			lines.join("\n")
		end
		
		def footer_section
			lines = []
			lines << "_Generated by Writers Room_"
			lines << "_Export Date: #{Time.current.strftime('%B %d, %Y at %I:%M %p')}_"
			lines << ""
			lines << "**Character Models Used:**"
			scene.characters.each do |char|
				model_info = char.model_info
				lines << "- **#{char.name}:** #{model_info[:model]} (#{model_info[:priority]})"
			end
			lines.join("\n")
		end
		
		def html_metadata
			parts = []
			parts << "<dl>"
			parts << "  <dt>Project:</dt><dd>#{escape_html(scene.project.title)}</dd>"
			parts << "  <dt>Status:</dt><dd>#{escape_html(scene.status.capitalize)}</dd>"
			parts << "  <dt>Characters:</dt><dd>#{escape_html(scene.characters.map(&:name).join(', '))}</dd>"
			
			if scene.location.present?
				parts << "  <dt>Location:</dt><dd>#{escape_html(scene.location)}</dd>"
			end
			
			if scene.completed_at
				parts << "  <dt>Completed:</dt><dd>#{scene.completed_at.strftime('%B %d, %Y at %I:%M %p')}</dd>"
				if scene.duration
					parts << "  <dt>Duration:</dt><dd>#{scene.duration.round(2)} seconds</dd>"
				end
			end
			
			if scene.setup.present?
				parts << "  <dt>Setup:</dt><dd>#{escape_html(scene.setup)}</dd>"
			end
			
			parts << "</dl>"
			parts.join("\n")
		end
		
		def html_transcript
			return "<p><em>No transcript available</em></p>" unless scene.transcript.present?
			
			# Convert markdown-style transcript to HTML
			html = scene.transcript
				.split("\n")
				.map do |line|
					if line.match?(/^\*\*([^:]+):\*\*\s+(.+)$/)
						# Dialog line
						character = $1
						text = $2
						"<div class='dialog'><span class='character'>#{escape_html(character)}:</span>#{escape_html(text)}</div>"
					elsif line.start_with?('---')
						"<hr>"
					elsif line.match?(/^#+\s+(.+)$/)
						# Header
						"<h3>#{escape_html($1)}</h3>"
					elsif line.strip.empty?
						"<br>"
					else
						# Stage direction or other text
						"<div class='direction'>#{escape_html(line)}</div>"
					end
				end
				.join("\n")
			
			html
		end
		
		def html_footer
			parts = []
			parts << "<p><em>Generated by Writers Room</em><br>"
			parts << "<em>Export Date: #{Time.current.strftime('%B %d, %Y at %I:%M %p')}</em></p>"
			parts << "<p><strong>Character Models Used:</strong></p>"
			parts << "<ul>"
			scene.characters.each do |char|
				model_info = char.model_info
				parts << "  <li><strong>#{escape_html(char.name)}:</strong> #{escape_html(model_info[:model])} (#{escape_html(model_info[:priority])})</li>"
			end
			parts << "</ul>"
			parts.join("\n")
		end
		
		def escape_html(text)
			return '' unless text
			text.to_s
				.gsub('&', '&amp;')
				.gsub('<', '&lt;')
				.gsub('>', '&gt;')
				.gsub('"', '&quot;')
				.gsub("'", '&#39;')
		end
	end
end
