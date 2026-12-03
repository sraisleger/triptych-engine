module Triptych
  class SunoController < ApplicationController
    # Liked-song checklist dashboard + JSON query API over the
    # suno-explorer export. Read-only against the export file;
    # state worth tracking is stored via snapshots (POST /suno/snapshot).
    def index
      report = Triptych::Suno::Report.call(scope: params[:scope])
      respond_to do |f|
        f.html { render html: Triptych::Views::Suno.new(report: report).render_in(view_context), layout: false }
        f.json { render json: report }
      end
    end

    def playlists
      report = Triptych::Suno::Report.call
      respond_to do |f|
        f.html { render html: Triptych::Views::SunoPlaylists.new(report: report).render_in(view_context), layout: false }
        f.json { render json: { playlists: report[:playlists], diff: report[:diff] } }
      end
    end

    # JSON query endpoints — the "manipulation" surface for other tools.
    def clips
      lib = library
      result = lib.filter(lib.clips,
        liked: flag(:liked), unlocked: flag(:unlocked), stem: flag(:stem),
        instrumental: flag(:instrumental), has_lyrics: flag(:has_lyrics),
        tag: params[:tag], song: params[:song], q: params[:q], type: params[:type])
      render json: { count: result.size, clips: result.map { |c| clip_json(c) } }
    end

    def clip
      c = library.find(params[:id])
      return head :not_found unless c
      render json: c
    end

    def songs
      lib = library
      rows = lib.song_rows(liked_only: params[:all] != "1", catalog: lib.catalog_state)
      render json: { count: rows.size, songs: rows.map { |r| r.except(:versions) } }
    end

    def genres
      render json: library.genre_coverage(liked_only: params[:all] != "1")
    end

    # Record current export state so future exports can be diffed.
    def snapshot
      path = library.snapshot!
      render json: { snapshot: path }
    end

    def diff
      render json: (library.diff_against_snapshot(params[:snapshot]) || { error: "no snapshots yet — POST /suno/snapshot first" })
    end

    private

    def library
      @library ||= Triptych::Suno::Library.new
    end

    def flag(name)
      return nil unless params.key?(name)
      params[name] == "1" || params[name] == "true"
    end

    def clip_json(c)
      { id: c["id"], title: c["title"], song: Triptych::Suno::Library.song_slug(c["title"]),
        liked: c["is_liked"], unlocked: c["is_download_unlocked"],
        stem: !c.dig("metadata", "stem_from_id").nil?,
        type: c.dig("metadata", "type"), model: c["model_name"],
        tags: c["display_tags"], created_at: c["created_at"],
        duration: c.dig("metadata", "duration"),
        has_lyrics: !c.dig("metadata", "prompt").to_s.strip.empty?,
        instrumental: !!c.dig("metadata", "make_instrumental") }
    end
  end
end
