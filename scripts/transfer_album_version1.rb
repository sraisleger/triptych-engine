#!/usr/bin/env ruby
# frozen_string_literal: true

require "fileutils"
require "find"
require "optparse"

# Transfers files from an external drive folder into VAMP/feed/demos.
# Written for a flaky 15-year-old USB HDD (JMicron JMS578 bridge) that
# stalls mid-read and drops off the USB bus. Uses rsync --append-verify
# so an interrupted file RESUMES where it left off on the next attempt
# instead of restarting from byte 0. Retries by default run forever
# (Ctrl-C to stop) so you can unplug/replug/remount between attempts.
module TransferAlbumVersion1
  VAMP_ROOT = File.expand_path("..", __dir__)
  SOURCE_DIR = "/media/scott/New Volume/PROFILES/EXAMPLE/PROJECTS/album/version1"
  DEST_DIR = File.join(VAMP_ROOT, "feed", "demos")
  RSYNC = "/usr/bin/rsync"

  def self.description
    <<~DESC
      transfer_album_version1.rb — resilient copy from a flaky external drive into VAMP.

      Source:      #{SOURCE_DIR}
      Destination: #{DEST_DIR}

      Usage:
        ruby scripts/transfer_album_version1.rb              # copy, resume across dropouts
        ruby scripts/transfer_album_version1.rb --dry-run    # preview only, no writes
        ruby scripts/transfer_album_version1.rb --move       # remove source files after verified copy
        ruby scripts/transfer_album_version1.rb --force      # redo files that already match
        ruby scripts/transfer_album_version1.rb --retries N  # attempts per file (0 = forever, default)
        ruby scripts/transfer_album_version1.rb --delay N    # seconds between retries (default 10)

      Behavior:
        - Recurses into subdirectories, preserving relative paths.
        - rsync --partial --inplace --append-verify: mid-file dropouts resume
          where they left off; a verified-finished file is never re-copied.
        - If the drive vanishes mid-copy the attempt fails fast, waits
          --delay seconds, and retries — replug/remount in the meantime.
        - Verifies each file by byte size; retries run until success or
          --retries is exhausted (Ctrl-C always works).

      Safety:
        - Never deletes from the source unless --move is passed.
        - Only writes inside #{DEST_DIR}.
        - If the drive is still dropping off the bus, fix the hardware
          first (powered hub / cable / different enclosure) — no script
          can outrun a device that disappears from the kernel.
    DESC
  end

  module_function

  def run(argv)
    options = { dry_run: false, move: false, force: false, retries: 0, delay: 10 }
    OptionParser.new do |o|
      o.banner = "Usage: ruby #{$PROGRAM_NAME} [options]"
      o.on("--dry-run", "Preview without writing") { options[:dry_run] = true }
      o.on("--move", "Move files instead of copying") { options[:move] = true }
      o.on("--force", "Overwrite existing destination files") { options[:force] = true }
      o.on("--retries N", Integer, "Attempts per file, 0 = forever (default)") { |v| options[:retries] = v }
      o.on("--delay N", Integer, "Seconds between retries (default 10)") { |v| options[:delay] = v }
      o.on("-h", "--help", "Show description") { puts description; exit 0 }
    end.parse!(argv)

    abort "rsync not found at #{RSYNC}" unless File.executable?(RSYNC)
    abort "Source not found: #{SOURCE_DIR} (drive mounted?)" unless Dir.exist?(SOURCE_DIR)
    FileUtils.mkdir_p(DEST_DIR) unless options[:dry_run]

    verb = options[:move] ? "move" : "copy"
    puts "#{options[:dry_run] ? '[DRY RUN] ' : ''}#{verb}: #{SOURCE_DIR} -> #{DEST_DIR}"

    files = source_files
    puts "Found #{files.size} file(s)"

    copied = skipped = failed = 0
    files.each do |src|
      rel = src.delete_prefix("#{SOURCE_DIR}/")
      dst = File.join(DEST_DIR, rel)

      unless File.exist?(src)
        if options[:dry_run]
          puts "  source missing (drive unplugged?): #{rel}"
          failed += 1
          next
        end
        puts "  source vanished — waiting for drive to come back: #{rel}"
        sleep options[:delay] until File.exist?(src)
      end
      size = File.size(src)

      if File.exist?(dst) && !options[:force] && File.size(dst) == size
        puts "  skip (exists, same size): #{rel}"
        skipped += 1
        next
      end

      if options[:dry_run]
        puts "  would #{verb}: #{rel} (#{format_bytes(size)})"
        copied += 1
        next
      end

      FileUtils.mkdir_p(File.dirname(dst))
      attempt = 0
      loop do
        attempt += 1
        puts "  attempt #{attempt}: #{rel} (#{format_bytes(size)}#{File.exist?(dst) ? ", resuming at #{format_bytes(File.size(dst))}" : ''})"
        ok = rsync_file(src, dst, move: options[:move]) && File.exist?(dst) && File.size(dst) == size
        if ok
          puts "  done: #{rel}"
          copied += 1
          break
        end
        if options[:retries] > 0 && attempt >= options[:retries]
          puts "  FAIL (gave up after #{attempt} attempts): #{rel}"
          failed += 1
          break
        end
        puts "    retrying in #{options[:delay]}s (replug/remount the drive if it dropped)…"
        sleep options[:delay]
        unless File.exist?(src)
          puts "    source vanished — waiting for drive to come back"
          sleep options[:delay] until File.exist?(src)
        end
      end
    end

    puts "Done. #{copied} #{options[:dry_run] ? 'planned' : verb + 'ed'}, #{skipped} skipped, #{failed} failed."
    exit(failed.zero? ? 0 : 1)
  end

  # One rsync attempt. --partial keeps an interrupted dest file;
  # --append-verify resumes it and re-verifies on the next attempt.
  def rsync_file(src, dst, move: false)
    cmd = [RSYNC, "-t", "--partial", "--inplace", "--append-verify",
           "--timeout=60", "--contimeout=10", "--human-readable"]
    cmd << "--remove-source-files" if move
    cmd += [src, dst]
    system(*cmd, out: $stderr, err: $stderr)
  rescue SystemCallError => e
    warn "    rsync failed to start: #{e.message}"
    false
  end

  def source_files
    files = []
    Find.find(SOURCE_DIR) do |path|
      files << path if File.file?(path)
    end
    files.sort
  end

  def format_bytes(n)
    return "#{n} B" if n < 1024
    return format("%.1f KB", n / 1024.0) if n < 1024**2
    return format("%.1f MB", n / 1024.0**2) if n < 1024**3

    format("%.2f GB", n / 1024.0**3)
  end
end

TransferAlbumVersion1.run(ARGV) if $PROGRAM_NAME == __FILE__
