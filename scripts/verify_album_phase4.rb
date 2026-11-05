# Phase 4 verification runner (album-variants spec §6 Phase 4):
#
# 1) Form-flow CRUD roundtrip — exercise Triptych::Albums::FormApply exactly
#    as the AlbumMaker posts it: create (non-creation-order positions), then
#    update (reorder + rename + pin a base override), plus the honest
#    failure paths (empty selection, dup position, unknown work, missing
#    variant row, unknown cohort, in-transaction failure leaves the album
#    untouched). Variant rows must update in place — session FKs depend on it.
# 2) Archive semantics — archived leaves Album.live, stays queryable.
# 3) View smoke renders — AlbumsIndex (shelf) and AlbumMaker (new + edit with
#    the per-track × variant resolution report) render to HTML; smoke output
#    lands in log/album_phase4_smoke_*.html.
# 4) Route presence — new/edit/update/archive live in the engine route table.
#
# Usage:  bin/rails runner scripts/verify_album_phase4.rb
# Safety: every album write happens inside one outer transaction that is
#         rolled back at the end — the dev DB is untouched. Views are pure
#         renders. Read-only for real rows.

class AlbumPhase4Verify
  TOKEN = "verify-token".freeze

  def self.description
    "Phase 4 checks: AlbumMaker form-flow CRUD roundtrip via FormApply (create/update/archive " \
      "+ failure paths) inside a rolled-back transaction, view smoke renders (shelf + maker), " \
      "and route presence. Run: bin/rails runner scripts/verify_album_phase4.rb. Writes roll back."
  end

  def self.run
    check_routes

    Triptych::Album.transaction do
      covers = Triptych::Take.segmented.where(kind: "cover")
      works = Triptych::Work.where(id: covers.select(:work_id)).order(:id).limit(3).to_a
      raise "need ≥2 works with ready covers" if works.size < 2

      cohorts = Triptych::StyleCohort.order(:id).limit(3).to_a
      raise "need ≥3 cohorts" if cohorts.size < 3

      variants = {
        "A" => { "name" => "Neon",   "style_cohort_id" => cohorts[0].id.to_s },
        "B" => { "name" => "Mellow", "style_cohort_id" => cohorts[1].id.to_s },
        "C" => { "name" => "Nitel",  "style_cohort_id" => cohorts[2].id.to_s }
      }

      # ── create: positions deliberately NOT in insertion order ──
      album = Triptych::Album.new
      Triptych::Albums::FormApply.call(
        album: album, title: "Verify Album",
        positions: { works[0].id.to_s => "2", works[1].id.to_s => "1" },
        overrides: {}, variants: variants
      )
      raise "create: slug not derived from title" unless album.slug == "verify-album"
      raise "create: track order wrong" if album.tracks_ordered.map(&:work_id) != [works[1].id, works[0].id]
      raise "create: expected 3 variants, got #{album.variants.count}" if album.variants.count != 3
      puts "create ok: id=#{album.id} order=#{album.tracks_ordered.map { |t| t.work.slug }.join(' → ')}"

      # ── update: reorder, pin a base override, keep variant rows in place ──
      take = covers.where(work_id: works[0].id).order(:id).first
      variant_ids_before = album.variants.order(:key).pluck(:id)
      Triptych::Albums::FormApply.call(
        album: album, title: "Verify Album v2",
        positions: { works[0].id.to_s => "1", works[1].id.to_s => "2" },
        overrides: { works[0].id.to_s => take.id.to_s },
        variants: variants
      )
      album.reload
      raise "update: order wrong" if album.tracks_ordered.map(&:work_id) != [works[0].id, works[1].id]
      raise "update: base override lost" if album.tracks_ordered.first.base_take_id != take.id
      raise "update: slug must stay stable" unless album.slug == "verify-album"
      raise "update: variant rows were replaced (session FKs would break)" \
        if album.variants.order(:key).pluck(:id) != variant_ids_before
      puts "update ok: reordered, override take=#{take.id} pinned, slug stable, variant rows kept"

      # ── report: every track × variant carries a resolution ──
      report = Triptych::Albums::VariantResolver.report(album)
      cells = report[:tracks].flat_map { |t| t[:variants].values.map { |v| v[:status] } }
      expected_cells = album.tracks.count * 3
      raise "report: expected #{expected_cells} cells, got #{cells.size}" unless cells.size == expected_cells
      puts "report ok: #{cells.size} track×variant cells, statuses=#{cells.tally.inspect}"

      # ── honest failure paths ──
      expect_error("empty selection") do
        Triptych::Albums::FormApply.call(album: Triptych::Album.new, title: "X",
                                          positions: {}, overrides: {}, variants: variants)
      end
      expect_error("duplicate position") do
        Triptych::Albums::FormApply.call(album: Triptych::Album.new, title: "X",
                                          positions: { works[0].id.to_s => "1", works[1].id.to_s => "1" },
                                          overrides: {}, variants: variants)
      end
      expect_error("unknown work") do
        Triptych::Albums::FormApply.call(album: Triptych::Album.new, title: "X",
                                          positions: { "999999999" => "1" },
                                          overrides: {}, variants: variants)
      end
      expect_error("missing variant row") do
        Triptych::Albums::FormApply.call(album: Triptych::Album.new, title: "X",
                                          positions: { works[0].id.to_s => "1" },
                                          overrides: {}, variants: variants.except("C"))
      end
      expect_error("unknown cohort") do
        Triptych::Albums::FormApply.call(album: Triptych::Album.new, title: "X",
                                          positions: { works[0].id.to_s => "1" }, overrides: {},
                                          variants: variants.merge("C" => { "name" => "Z", "style_cohort_id" => "999999999" }))
      end

      # ── in-transaction failure leaves the album untouched (savepoint) ──
      track_count = album.tracks.count
      expect_error("unknown override take (mid-transaction)") do
        Triptych::Albums::FormApply.call(
          album: album, title: "Verify Album v3",
          positions: { works[0].id.to_s => "1", works[1].id.to_s => "2" },
          overrides: { works[1].id.to_s => "999999999" },
          variants: variants
        )
      end
      album.reload
      raise "failed in-transaction apply mutated album (tracks #{track_count} → #{album.tracks.count})" \
        if album.tracks.count != track_count
      raise "failed in-transaction apply changed title" if album.title != "Verify Album v2"
      puts "failure paths ok: honest errors + savepoint rollback leaves album untouched"

      # ── archive semantics ──
      album.update!(state: "archived")
      raise "archived album still on the shelf" if Triptych::Album.live.exists?(album.id)
      raise "archived album not queryable" unless Triptych::Album.exists?(album.id)
      puts "archive ok: leaves Album.live, stays queryable"

      # ── view smoke renders ──
      smoke_shelf
      smoke_maker_new(works, cohorts)
      smoke_maker_edit(album, report)

      raise ActiveRecord::Rollback, "verify complete — rolling back"
    end

    raise "verify album persisted — rollback failed" if Triptych::Album.exists?(slug: "verify-album")
    puts "FORMFLOW_ROLLBACK_OK — all writes rolled back; dev DB untouched"
    puts "PHASE4_VERIFY_OK"
  end

  # ── routes ──

  def self.check_routes
    routes = Rails.application.routes
    [
      ["GET",   "/trip/albums/new",       { controller: "triptych/albums", action: "new" }],
      ["GET",   "/trip/albums/1/edit",    { controller: "triptych/albums", action: "edit" }],
      ["PATCH", "/trip/albums/1",         { controller: "triptych/albums", action: "update" }],
      ["PATCH", "/trip/albums/1/archive", { controller: "triptych/albums", action: "archive" }],
      ["GET",   "/trip/albums",           { controller: "triptych/albums", action: "index" }],
      ["POST",  "/trip/albums",           { controller: "triptych/albums", action: "create" }]
    ].each do |method, path, expected|
      got = routes.recognize_path(path, method: method).slice(:controller, :action)
      raise "route #{method} #{path} → #{got.inspect}, expected #{expected.inspect}" unless got == expected
      puts "route ok: #{method} #{path} → #{expected[:action]}"
    end
  end

  # ── view smokes ──

  def self.smoke_shelf
    albums = Triptych::Album.live.order(:id)
    html = Triptych::Views::AlbumsIndex.new(albums: albums, token: TOKEN).call
    File.write("log/album_phase4_smoke_shelf.html", html)
    raise "shelf smoke: no album cards" if albums.any? && !html.include?("album-card")
    raise "shelf smoke: no new-album link" unless html.include?("/trip/albums/new")
    raise "shelf smoke: no archive form" unless html.include?("authenticity_token")
    puts "shelf smoke ok: #{html.bytesize} bytes (#{albums.size} live albums) → log/album_phase4_smoke_shelf.html"
  end

  def self.smoke_maker_new(works, cohorts)
    html = Triptych::Views::AlbumMaker.new(
      album: nil, works: picker_works, cohorts: picker_cohorts,
      report: nil, token: TOKEN
    ).call
    File.write("log/album_phase4_smoke_maker_new.html", html)
    raise "maker-new smoke: no form action" unless html.include?("action=\"/trip/albums\"")
    raise "maker-new smoke: no _method=patch expected (new form)" if html.include?("_method")
    raise "maker-new smoke: missing position inputs" if works.size > html.scan(/name="positions\[/).size
    raise "maker-new smoke: expected 3 variant rows" unless html.scan(/name="variants\[[ABC]\]\[name\]"/).size == 3
    puts "maker-new smoke ok: #{html.bytesize} bytes → log/album_phase4_smoke_maker_new.html"
  end

  def self.smoke_maker_edit(album, report)
    html = Triptych::Views::AlbumMaker.new(
      album: album, works: picker_works, cohorts: picker_cohorts,
      report: report, token: TOKEN
    ).call
    File.write("log/album_phase4_smoke_maker_edit.html", html)
    raise "maker-edit smoke: wrong form action" unless html.include?("action=\"/trip/albums/#{album.id}\"")
    raise "maker-edit smoke: no _method=patch" unless html.include?("_method")
    raise "maker-edit smoke: title not prefilled" unless html.include?("Verify Album v2")
    raise "maker-edit smoke: no resolution badges" unless html.include?("badge matched")
    expected_badges = album.tracks.count * 3
    raise "maker-edit smoke: expected #{expected_badges} badges, got #{html.scan(/class=\"badge /).size}" \
      unless html.scan(/class="badge /).size == expected_badges
    puts "maker-edit smoke ok: #{html.bytesize} bytes (#{expected_badges} badges) → log/album_phase4_smoke_maker_edit.html"
  end

  # ── shared with the controller's picker helpers ──

  def self.picker_works
    covers = Triptych::Take.segmented.where(kind: "cover")
    Triptych::Work.where(id: covers.select(:work_id)).order(:title).map do |work|
      takes = covers.where(work_id: work.id).order(:id)
      {
        id: work.id, title: work.title, slug: work.slug,
        ready_covers: takes.count,
        cohorts: takes.where.not(style_cohort_id: nil).distinct.count(:style_cohort_id),
        takes: takes.map { |t| { id: t.id, cohort: t.style_cohort&.name, cohort_slug: t.style_cohort&.slug } }
      }
    end
  end

  def self.picker_cohorts
    Triptych::StyleCohort.order(:slug).map { |c| { id: c.id, slug: c.slug, name: c.name } }
  end

  def self.expect_error(label)
    yield
    raise "#{label}: expected an ArgumentError, got none"
  rescue ArgumentError => e
    raise "#{label}: wrong error class" unless e.is_a?(ArgumentError)
    puts "  expect_error ok (#{label}): #{e.message}"
  end
end

AlbumPhase4Verify.run
