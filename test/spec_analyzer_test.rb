require "test_helper"

class SpecAnalyzerTest < Minitest::Test
  SAMPLE_SPEC = <<~SPEC
    # My Story

    ## Premise
    A detective investigates a mysterious disappearance.

    ## Characters
    ### The Detective
    Smart and cynical.

    ### The Informant
    Knows more than they let on.

    ## Plot Structure
    - [ ] Define the inciting incident
    - [ ] Name the villain [Name TBD]
    - [x] Set the time period

    ## Themes
    Trust and betrayal. [TBD: explore redemption angle]
    Some inline TBD here too.
  SPEC

  def setup
    @analyzer = WritersRoom::SpecAnalyzer.new(SAMPLE_SPEC)
  end

  def test_extract_sections
    sections = @analyzer.extract_sections
    assert_includes sections, "Premise"
    assert_includes sections, "Characters"
    assert_includes sections, "Plot Structure"
    assert_includes sections, "Themes"
    assert_match(/detective/, sections["Premise"].downcase)
  end

  def test_extract_open_questions
    questions = @analyzer.extract_open_questions
    assert_equal 2, questions.length
    assert questions.all? { |q| q['answered'] == false }
    assert questions.all? { |q| q['id'].is_a?(Integer) }
    assert_match(/inciting/, questions[0]['text'].downcase)
    assert_match(/villain/, questions[1]['text'].downcase)
  end

  def test_open_questions_have_section
    questions = @analyzer.extract_open_questions
    assert_equal "Plot Structure", questions[0]['section']
    assert_equal "Plot Structure", questions[1]['section']
  end

  def test_checked_items_excluded_from_open_questions
    questions = @analyzer.extract_open_questions
    refute questions.any? { |q| q['text'].match?(/time period/i) }
  end

  def test_extract_tbd_items
    tbds = @analyzer.extract_tbd_items
    assert tbds.any? { |t| t.match?(/name/i) }
    assert tbds.any? { |t| t.match?(/redemption/i) }
    assert tbds.any? { |t| t == 'TBD (inline)' }
  end

  def test_extract_characters
    characters = @analyzer.extract_characters
    assert_includes characters, "Detective"
    assert_includes characters, "Informant"
    assert_equal 2, characters.length
  end

  def test_analyze_returns_all_keys
    result = @analyzer.analyze
    assert_includes result, :sections
    assert_includes result, :open_questions
    assert_includes result, :tbd_items
    assert_includes result, :characters
    assert_includes result, :summary
  end

  def test_build_summary
    summary = @analyzer.build_summary
    assert_match(/\d+ sections/, summary)
    assert_match(/\d+ open/, summary)
    assert_match(/\d+ TBD/, summary)
  end

  def test_empty_spec
    analyzer = WritersRoom::SpecAnalyzer.new("")
    assert_equal({}, analyzer.extract_sections)
    assert_equal [], analyzer.extract_open_questions
    assert_equal [], analyzer.extract_tbd_items
    assert_equal [], analyzer.extract_characters
  end

  def test_nil_input
    analyzer = WritersRoom::SpecAnalyzer.new(nil)
    assert_equal({}, analyzer.extract_sections)
    assert_equal [], analyzer.extract_open_questions
  end
end
