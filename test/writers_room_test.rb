require "test_helper"

class WritersRoomTest < Minitest::Test
  def test_version_constant_exists
    assert WritersRoom::VERSION
    assert_match(/\d+\.\d+\.\d+/, WritersRoom::VERSION)
  end

  def test_error_class_exists
    assert WritersRoom::Error < StandardError
  end

  def test_wr_shortcut
    assert_equal WritersRoom, WR
  end
end
