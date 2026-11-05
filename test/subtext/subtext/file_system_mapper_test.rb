require_relative "../test_helper"

class FileSystemMapperTest < Minitest::Test
	def test_path_to_namespace_maps_ruby_path_under_root
		Dir.mktmpdir do |dir|
			mapper = Subtext::I18n::FileSystemMapper.new(dir)
			namespace = mapper.path_to_namespace(File.join(dir, "app/models/user.rb"))
			assert_equal "project.app.models.user", namespace
		end
	end

	def test_namespace_to_path_roundtrips
		Dir.mktmpdir do |dir|
			mapper = Subtext::I18n::FileSystemMapper.new(dir)
			path = mapper.namespace_to_path("project.app.models.user")
			assert_equal Pathname.new(File.join(dir, "app/models/user.rb")), path
		end
	end

	def test_map_project_returns_namespace_to_file_path_and_skips_non_rb
		Dir.mktmpdir do |dir|
			FileUtils.mkdir_p(File.join(dir, "app/models"))
			File.write(File.join(dir, "app/models/user.rb"), "class User; end\n")
			File.write(File.join(dir, "app/models/readme.md"), "ignore me\n")
			File.write(File.join(dir, "app/models/config.yml"), "ignore: true\n")

			mapper = Subtext::I18n::FileSystemMapper.new(dir)
			mapping = mapper.map_project

			assert_equal 1, mapping.size
			assert mapping.key?("project.app.models.user")
			assert_equal File.join(dir, "app/models/user.rb"), mapping["project.app.models.user"]
		end
	end
end
