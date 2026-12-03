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
    attr_accessor :med_db_path, :catalog_source_dir, :media_root, :python_scripts_dir,
                  :analysis_output_dir, :section_maps_dir, :alignment_output_dir,
                  :legacy_med_db_path, :suno_export_path

    ENGINE_ROOT = File.expand_path("../..", __dir__)

    def initialize
      # Triptych's own catalog (MED-format SQLite). Default: engine-local
      # media/catalog.db (gitignored). The frozen MED-era catalog was copied
      # in as media/med_catalog_reference.db (2026-11-16) for selective
      # backfill — vendor/MED itself is no longer a runtime dependency.
      @media_root = ENV.fetch("TRIPTYCH_MEDIA_ROOT", File.join(ENGINE_ROOT, "media"))
      @med_db_path = ENV.fetch("TRIPTYCH_MED_DB_PATH", File.join(@media_root, "catalog.db"))
      @catalog_source_dir = ENV.fetch("TRIPTYCH_CATALOG_SOURCE_DIR", File.join(ENGINE_ROOT, "data/CATALOG"))
      @suno_export_path = ENV.fetch("TRIPTYCH_SUNO_EXPORT", File.join(ENGINE_ROOT, "data/suno-explorer-full-backup-2026-11-06.json"))
      @legacy_med_db_path = ENV.fetch("TRIPTYCH_LEGACY_MED_DB_PATH", File.join(@media_root, "med_catalog_reference.db"))

      # Python analysis sidecar — extracted from vendor/MED into the engine
      # (2026-11-16); runs under system python3, no venv needed.
      @python_scripts_dir = ENV.fetch("TRIPTYCH_PYTHON_SCRIPTS_DIR", File.join(ENGINE_ROOT, "beat_analyzer"))
      @analysis_output_dir = ENV.fetch("TRIPTYCH_ANALYSIS_OUTPUT_DIR", File.join(@media_root, "analysis"))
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
