require_relative "lib/triptych/version"

Gem::Specification.new do |spec|
  spec.name = "triptych"
  spec.version = Triptych::VERSION
  spec.authors = [ "GuyMcMann" ]
  spec.email = [ "guymcmann213@gmail.com" ]

  spec.summary = "An engine-based media streaming media player with narrative engine"
  spec.description = "under development"
  spec.homepage = "https://github.com/madbomber/writers_room"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.0.0"

  spec.metadata["allowed_push_host"] = "https://rubygems.org"
  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = "https://github.com/sraisleger/triptych-engine"
  spec.metadata["changelog_uri"] = "https://github.com/sraisleger/triptych-engine/CHANGELOG.md"

  spec.files = Dir.chdir(__dir__) do
    Dir.glob("**/*").reject do |f|
      (File.expand_path(f) == __FILE__) ||
        f.start_with?(*%w[test/ spec/ features/ .git .github appvesor Gemfile]) ||
        File.directory?(f)
    end
  end
  spec.bindir = "bin"
  spec.executables = []
  spec.require_paths = [ "lib" ]

  # Runtime dependencies
  spec.add_dependency "zeitwerk", "~> 2.6"
  spec.add_dependency "sqlite3", ">= 2.0"
  spec.add_dependency "thor", "~> 1.3"
  spec.add_dependency "ruby_llm", ">= 1.8"
  spec.add_dependency "debug_me", ">= 1.0"
  spec.add_dependency "redis", ">= 5.0"
  spec.add_dependency "local_bus", ">= 0.0.1"

  spec.add_dependency "acts-as-taggable-on", ">= 10.0"
end
