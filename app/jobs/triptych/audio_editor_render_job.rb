# frozen_string_literal: true

module Triptych
  # Runs an AudioEditor::Render (ffmpeg cut/stitch/split) off the request thread.
  class AudioEditorRenderJob < ApplicationJob
    queue_as :default

    def perform(render_id)
      render = Triptych::AudioEditor::Render.active.find(render_id)
      return if render.finished?

      Triptych::AudioEditor::Renderer.new(render).run!
    end
  end
end
