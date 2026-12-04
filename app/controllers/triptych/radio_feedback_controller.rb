# frozen_string_literal: true

module Triptych
  # /trip/radio/feedback — listener feedback capture for the tombstone radio.
  #
  #   POST { item_id, rating?, affect[], at_seconds, heard_seconds, heard_pct,
  #          completed, lane_id, source }  → 201 + rating row
  #   GET                                   → ratings map for the current listener
  #
  # Explicit acts carry a rating (up/down/fav). Implicit acts (completion /
  # early-skip telemetry) omit it — spec v0.3 §v2. Append-only: re-rating
  # creates a new row; GET supersedes by latest.
  class RadioFeedbackController < ApplicationController
    # GET /trip/radio/feedback
    def index
      render json: {
        ratings: Triptych::Feedback::Rating.current_map,
        vocabulary: vocabulary
      }
    end

    # POST /trip/radio/feedback
    def create
      item = Triptych::Playlists::Item.active.find_by(id: params[:item_id])
      return render(json: { error: "unknown item" }, status: :not_found) unless item

      rating = params[:rating].presence
      if rating.nil? && !implicit_payload?
        return render(json: { error: "rating or implicit heard data required" }, status: :unprocessable_entity)
      end

      row = Triptych::Feedback::Rating.record!(
        item: item,
        rating: rating,
        affect: Array(params[:affect]),
        lane_id: params[:lane_id],
        at_seconds: params[:at_seconds],
        heard_seconds: params[:heard_seconds],
        heard_pct: params[:heard_pct],
        completed: params[:completed],
        source: rating.present? ? "explicit" : "implicit"
      )
      render json: row_json(row), status: :created
    rescue ActiveRecord::RecordInvalid => e
      render json: { error: e.record.errors.full_messages.to_sentence }, status: :unprocessable_entity
    end

    private

    def implicit_payload?
      params[:heard_seconds].present? || params[:heard_pct].present? ||
        params[:completed].present?
    end

    def vocabulary
      {
        ratings: Triptych::Feedback::Rating::RATINGS,
        affects: Triptych::Feedback::Rating::AFFECTS.transform_values { |v| v[:label] },
        affect_emoji: Triptych::Feedback::Rating::AFFECTS.transform_values { |v| v[:emoji] }
      }
    end

    def row_json(row)
      {
        id: row.id,
        item_id: row.parent_id,
        rating: row.rating,
        affect: row.affect,
        at_seconds: row.at_seconds,
        heard_seconds: row.heard_seconds,
        heard_pct: row.heard_pct,
        completed: row.completed?,
        source: row.source,
        created_at: row.created_at&.iso8601
      }
    end
  end
end
