require "test_helper"

class TranscriptExporterTest < Minitest::Test
  StubProject = Struct.new(:title, keyword_init: true)
  StubCharacter = Struct.new(:name, :description, keyword_init: true) do
    def model_info
      { model: "test-model", priority: "primary" }
    end
  end
  StubScene = Struct.new(:name, :status, :transcript, :setup, :location,
    :completed_at, :started_at, :characters, :project, keyword_init: true) do
    def duration
      return nil unless started_at && completed_at
      completed_at - started_at
    end
  end

  def setup
    @project = StubProject.new(title: "Test Project")
    @characters = [
      StubCharacter.new(name: "Alice", description: "The protagonist"),
      StubCharacter.new(name: "Bob", description: "The antagonist")
    ]
    @scene = StubScene.new(
      name: "The Confrontation",
      status: "completed",
      transcript: "**Alice:** We need to talk.\n\n**Bob:** Do we?",
      setup: "Alice enters Bob's office.",
      location: "Bob's Office",
      completed_at: Time.parse("2026-06-27 10:00:00"),
      started_at: Time.parse("2026-06-27 09:55:00"),
      characters: @characters,
      project: @project
    )
  end

  def test_markdown_export
    result = WritersRoom::TranscriptExporter.new(@scene, format: :markdown).export
    assert_match(/# The Confrontation/, result)
    assert_match(/Test Project/, result)
    assert_match(/Alice.*We need to talk/, result)
    assert_match(/Bob.*Do we/, result)
    assert_match(/Writers Room/, result)
  end

  def test_html_export
    result = WritersRoom::TranscriptExporter.new(@scene, format: :html).export
    assert_match(/<!DOCTYPE html>/, result)
    assert_match(/The Confrontation/, result)
    assert_match(/<div class='dialog'>/, result)
    assert_match(/Alice/, result)
  end

  def test_plain_export
    result = WritersRoom::TranscriptExporter.new(@scene, format: :plain).export
    assert_match(/THE CONFRONTATION/, result)
    assert_match(/Test Project/, result)
    assert_match(/Alice.*We need to talk/, result)
  end

  def test_filename_markdown
    exporter = WritersRoom::TranscriptExporter.new(@scene, format: :markdown)
    assert_match(/\.md$/, exporter.filename)
    assert_match(/the-confrontation/, exporter.filename)
  end

  def test_filename_html
    exporter = WritersRoom::TranscriptExporter.new(@scene, format: :html)
    assert_match(/\.html$/, exporter.filename)
  end

  def test_filename_plain
    exporter = WritersRoom::TranscriptExporter.new(@scene, format: :plain)
    assert_match(/\.txt$/, exporter.filename)
  end

  def test_invalid_format_raises
    assert_raises(ArgumentError) do
      WritersRoom::TranscriptExporter.new(@scene, format: :pdf)
    end
  end

  def test_formats_constant
    assert_includes WritersRoom::TranscriptExporter::FORMATS, "markdown"
    assert_includes WritersRoom::TranscriptExporter::FORMATS, "html"
    assert_includes WritersRoom::TranscriptExporter::FORMATS, "plain"
    refute_includes WritersRoom::TranscriptExporter::FORMATS, "pdf"
  end

  def test_empty_transcript
    @scene.transcript = nil
    result = WritersRoom::TranscriptExporter.new(@scene, format: :markdown).export
    assert_match(/No transcript available/, result)
  end
end
