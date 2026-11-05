require_relative "../triptych_test_helper"

# ── Listener model tests ──────────────────────────────────────

class TestListenerModel < Minitest::Test
  def test_listener_default_exists
    listener = Triptych::Listener.default
    refute_nil listener
    assert_equal "default", listener.name
  end

  def test_listener_default_is_idempotent
    l1 = Triptych::Listener.default
    l2 = Triptych::Listener.default
    assert_equal l1.id, l2.id
  end

  def test_listener_display_name
    listener = Triptych::Listener.default
    assert_equal "Default", listener.display_name
  end

  def test_listener_validates_name_presence
    invalid = Triptych::Listener.new(name: nil)
    refute invalid.valid?
  end

  def test_listener_validates_name_uniqueness
    existing = Triptych::Listener.default
    duplicate = Triptych::Listener.new(name: existing.name)
    refute duplicate.valid?
  end
end

# ── Segmenter mode tests ──────────────────────────────────────

class TestSegmenterModes < Minitest::Test
  def test_segmenter_accepts_masters_mode
    take = Triptych::Take.first
    seg = Triptych::Render::Segmenter.new(take: take, mode: :masters)
    assert_equal "masters", seg.mode
  end

  def test_segmenter_accepts_split_track_mode
    take = Triptych::Take.first
    seg = Triptych::Render::Segmenter.new(take: take, mode: :split_track)
    assert_equal "split_track", seg.mode
  end

  def test_segmenter_accepts_multitrack_mode
    take = Triptych::Take.first
    seg = Triptych::Render::Segmenter.new(take: take, mode: :multitrack)
    assert_equal "multitrack", seg.mode
  end

  def test_segmenter_segment_dir_includes_mode
    take = Triptych::Take.first
    seg = Triptych::Render::Segmenter.new(take: take, mode: :split_track)
    assert_includes seg.segment_dir, "split_track"
  end

  def test_build_masters_cmd_produces_valid_ffmpeg_array
    take = Triptych::Take.first
    seg = Triptych::Render::Segmenter.new(take: take, mode: :masters)
    cmd = seg.send(:build_masters_cmd, 0.0, 6.0, "/tmp/test.m4s")
    assert cmd.is_a?(Array)
    assert_equal "ffmpeg", cmd.first
    assert_equal "/tmp/test.m4s", cmd.last
  end
end

# ── Composer multi-take playlist tests ────────────────────────

class TestComposerPlaylist < Minitest::Test
  def test_composer_produces_valid_m3u8_header
    session = Triptych::Session.first
    return skip "no sessions" unless session

    m3u8 = Triptych::Playlist::Composer.new(session: session).call
    assert_includes m3u8, "#EXTM3U"
    assert_includes m3u8, "#EXT-X-VERSION:7"
    assert_includes m3u8, "#EXT-X-MAP"
    assert_includes m3u8, "#EXT-X-MEDIA-SEQUENCE:0"
  end

  def test_composer_empty_splice_log_uses_current_take
    session = Triptych::Session.first
    return skip "no sessions" unless session

    m3u8 = Triptych::Playlist::Composer.new(session: session).call
    # Should produce at least the header lines
    lines = m3u8.lines
    assert lines.size >= 5
  end

  def test_composer_with_splice_log_includes_take_id_params
    take_ids = Triptych::Segment.ready.distinct.pluck(:take_id)
    skip "need 2 takes with segments" if take_ids.size < 2

    take_a = Triptych::Take.find(take_ids[0])
    take_b = Triptych::Take.find(take_ids[1])

    session = Triptych::Session.create!(
      listener: Triptych::Listener.default,
      current_take: take_b,
      stream_mode: "masters",
      state: "live",
      splice_log: [
        { "from_take_id" => take_a.id, "to_take_id" => take_b.id,
          "splice_time" => 12.0, "segment_index" => 2, "seam_id" => 1 }
      ]
    )

    begin
      m3u8 = Triptych::Playlist::Composer.new(session: session).call
      assert_includes m3u8, "take_id="
      assert_includes m3u8, "actual_seq="
      # Should have segments from both takes
      assert_includes m3u8, "take_id=#{take_a.id}"
      assert_includes m3u8, "take_id=#{take_b.id}"
    ensure
      session.destroy
    end
  end

  def test_composer_closed_session_has_endlist
    take = Triptych::Take.first
    session = Triptych::Session.create!(
      listener: Triptych::Listener.default,
      current_take: take,
      stream_mode: "masters",
      state: "closed"
    )

    begin
      m3u8 = Triptych::Playlist::Composer.new(session: session).call
      assert_includes m3u8, "#EXT-X-ENDLIST"
    ensure
      session.destroy
    end
  end

  def test_composer_live_session_no_endlist
    take = Triptych::Take.first
    session = Triptych::Session.create!(
      listener: Triptych::Listener.default,
      current_take: take,
      stream_mode: "masters",
      state: "live"
    )

    begin
      m3u8 = Triptych::Playlist::Composer.new(session: session).call
      refute_includes m3u8, "#EXT-X-ENDLIST"
    ensure
      session.destroy
    end
  end
end

# ── Session model tests ───────────────────────────────────────

class TestSessionModel < Minitest::Test
  def test_session_states_constant
    assert_includes Triptych::Session::STATES, "live"
    assert_includes Triptych::Session::STATES, "paused"
    assert_includes Triptych::Session::STATES, "closed"
  end

  def test_session_stream_modes_constant
    assert_includes Triptych::Session::STREAM_MODES, "masters"
    assert_includes Triptych::Session::STREAM_MODES, "split_track"
    assert_includes Triptych::Session::STREAM_MODES, "multitrack"
  end

  def test_session_live_scope
    live = Triptych::Session.live
    assert live.all? { |s| s.state == "live" }
  end

  def test_session_polymorphic_listener
    listener = Triptych::Listener.default
    session = Triptych::Session.new(
      listener: listener,
      stream_mode: "masters",
      state: "live"
    )
    assert_equal listener, session.listener
    assert_equal "Triptych::Listener", session.listener_type
  end

  def test_session_splice_log_defaults_to_empty_array
    session = Triptych::Session.new
    assert_equal [], session.splice_log
  end
end

# ── CutEvent model tests ──────────────────────────────────────

class TestCutEventModel < Minitest::Test
  def test_cut_event_kinds
    assert_includes Triptych::CutEvent::KINDS, "seam"
    assert_includes Triptych::CutEvent::KINDS, "segment"
    assert_includes Triptych::CutEvent::KINDS, "feedback"
  end
end

# ── PromptCodeMigration tests (regression for C3 collision) ──

class TestPromptCodeMigration < Minitest::Test
  def test_migrate_c3_old_format
    # C3 is both old-format (C-set prompt 3) and new-format (Cups suit, variant 3)
    # Old format should win — C3 maps to Wr2
    result = VisualFingerprint::PromptCodeMigration.migrate_code("C3")
    assert_equal "Wr2", result
  end

  def test_migrate_w3_new_format_passes_through
    # W3 is only new-format (Wands suit, variant 3) — should pass through
    result = VisualFingerprint::PromptCodeMigration.migrate_code("W3")
    assert_equal "W3", result
  end

  def test_migrate_a1_old_format
    result = VisualFingerprint::PromptCodeMigration.migrate_code("A1")
    assert_equal "S0", result
  end

  def test_old_format_detection
    assert VisualFingerprint::PromptCodeMigration.old_format?("A1")
    assert VisualFingerprint::PromptCodeMigration.old_format?("B5")
    assert VisualFingerprint::PromptCodeMigration.old_format?("C3")
  end

  def test_new_format_detection
    assert VisualFingerprint::PromptCodeMigration.new_format?("W3")
    assert VisualFingerprint::PromptCodeMigration.new_format?("SR0")
    assert VisualFingerprint::PromptCodeMigration.new_format?("C3")  # ambiguous
  end
end
