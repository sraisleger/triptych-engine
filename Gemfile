source "https://rubygems.org"

# Specify your gem's dependencies in triptych.gemspec
gemspec

# Local library dependencies — all at /home/scott/projects/2026/LIBS/{name}
# These will be separated into their respective gemspecs after initial integration
LIBS_BASE = "/home/scott/projects/2026/LIBS"

# gem "prompt_controls", path: "#{LIBS_BASE}/PROMPT_CONTROLS"
# gem "chi",            path: "#{LIBS_BASE}/CHI"
gem "vent",           path: "#{LIBS_BASE}/VENT"
gem "guise",          path: "#{LIBS_BASE}/GUISE"
gem "leashed",        path: "#{LIBS_BASE}/LEASHED"
gem "reg",            path: "#{LIBS_BASE}/REG"
gem "rez",            path: "#{LIBS_BASE}/REZ"

# gem "impeccable-style"
gem "rake"
gem 'rails_icons'
gem 'acts-as-taggable-on', '>= 10.0'

group :development, :test do
  gem "minitest", "~> 5.0"
  gem "debug_me", ">= 1.0"
  gem 'factory_bot_rails'
end
