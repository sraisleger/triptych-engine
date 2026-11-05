module WritersRoom
	class SceneExecutionJob < ApplicationJob
		queue_as :default

		retry_on StandardError, wait: 30.seconds, attempts: 3

		def perform(scene_id, streaming: true)
			scene = Scene.find(scene_id)

			Rails.logger.info("Starting scene execution for scene #{scene_id} (streaming: #{streaming})")

			subtext_engine = if scene.project&.subtext_enabled? && defined?(Subtext)
				begin
					engine = WritersRoom::SubtextBehaviorEngine.new(scene.project)
					engine
				rescue => e
					Rails.logger.warn("Failed to initialize SubtextBehaviorEngine: #{e.message}")
					nil
				end
			end

			director = if streaming
				StreamingSceneDirector.new(scene, subtext_engine: subtext_engine)
			else
				SceneDirector.new(scene, subtext_engine: subtext_engine)
			end

			success = director.execute

			if success
				Rails.logger.info("Scene #{scene_id} completed successfully")
			else
				Rails.logger.error("Scene #{scene_id} failed: #{director.errors.join(', ')}")
				scene.update(status: 'failed', completed_at: Time.current)
			end

		rescue ActiveRecord::RecordNotFound
			Rails.logger.error("Scene #{scene_id} not found")
		rescue => e
			Rails.logger.error("Scene execution job failed for scene #{scene_id}: #{e.message}")

			scene&.update(
				status: 'failed',
				completed_at: Time.current
			)

			raise e
		end
	end
end
