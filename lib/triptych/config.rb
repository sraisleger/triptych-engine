module Triptych
  class << self
    def config
      @config ||= Configuration.new
    end

    def configure
      yield config
    end
  end

  class Configuration
    attr_accessor :med_db_path, :python_scripts_dir, :analysis_output_dir, :section_maps_dir, :alignment_output_dir

    def initialize
      @med_db_path = ENV.fetch("TRIPTYCH_MED_DB_PATH", "/home/scott/projects/2026/PRJ/HQ/STUDIO/MED/catalog.db")
      @python_scripts_dir = ENV.fetch("TRIPTYCH_PYTHON_SCRIPTS_DIR", "/home/scott/projects/2026/PRJ/HQ/STUDIO/MED/beat_analyzer")
      @analysis_output_dir = ENV.fetch("TRIPTYCH_ANALYSIS_OUTPUT_DIR", "/home/scott/projects/2026/PRJ/HQ/STUDIO/MED/catalog")
      @section_maps_dir = ENV.fetch("TRIPTYCH_SECTION_MAPS_DIR", "#{@analysis_output_dir}/section_maps")
      @alignment_output_dir = ENV.fetch("TRIPTYCH_ALIGNMENT_OUTPUT_DIR", "#{@analysis_output_dir}/alignment")
    end

    def detect_script
      File.join(python_scripts_dir, "detect_sections.py")
    end

    def align_script
      File.join(python_scripts_dir, "align_transients.py")
    end
  end
end
