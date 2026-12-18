#!/usr/bin/env ruby
# frozen_string_literal: true
#
# Generates thumbnail derivatives for every tarot card image into
# app/assets/images/tarot/thumbs/, mirroring the suit folder structure.

require "fileutils"
require "optparse"

class TarotThumbnails
  ROOT = File.expand_path("..", __dir__)
  IMAGES_DIR = File.join(ROOT, "app/assets/images/tarot")
  THUMBS_DIR = File.join(IMAGES_DIR, "thumbs")
  EXT = /\.(png|jpe?g|webp)\z/i

  def self.description
    <<~DESC
      Purpose: shrink the full-size tarot art (~1344x1792) into small webp
      thumbnails for fast loading (e.g. the /trip/stage endpoint). Output goes
      to app/assets/images/tarot/thumbs/<suit>/<name>.webp — deliberately NOT
      inside the suit dirs, since Triptych::StageArt globs tarot/<suit>/* and
      would deal thumbnails as cards. Alpha is preserved; originals untouched.
      Usage: ruby scripts/tarot_thumbnails.rb [--apply] [--width N] [--quality N] [--format webp|png] [--png-only]
      Safety: dry-run by default; --apply writes new files only (never edits
      sources). Existing thumbnails are overwritten on re-run — safe to repeat
      after new art drops. Requires ImageMagick 6 (`convert`) with webp support.
    DESC
  end

  def initialize(apply: false, width: 512, quality: 82, format: "webp", png_only: false)
    @apply = apply
    @width = width
    @quality = quality
    @format = format
    @pattern = png_only ? /\.png\z/i : EXT
  end

  def run
    puts self.class.description
    puts @apply ? "MODE: APPLY (writing thumbnails)\n\n" : "MODE: DRY-RUN (no changes; pass --apply to write)\n\n"
    abort "ERROR: `convert` (ImageMagick) not found on PATH." unless system("convert", "-version", out: File::NULL)

    files = Dir.glob(File.join(IMAGES_DIR, "**", "*"))
               .select { |p| File.file?(p) && File.basename(p).match?(@pattern) }
               .reject { |p| p.start_with?("#{THUMBS_DIR}/") }
               .sort
    puts "#{files.size} image(s) under #{IMAGES_DIR}\n\n"

    total_in = total_out = written = 0
    files.each do |src|
      rel = src.delete_prefix("#{IMAGES_DIR}/")
      dest = File.join(THUMBS_DIR, rel.sub(EXT, ".#{@format}"))

      if @apply
        FileUtils.mkdir_p(File.dirname(dest))
        system("convert", src, "-auto-orient", "-resize", "#{@width}x>",
               "-strip", "-quality", @quality.to_s, dest, exception: true)
        in_kb = File.size(src) / 1024
        out_kb = File.size(dest) / 1024
        total_in += in_kb
        total_out += out_kb
        puts "  thumb #{rel} -> thumbs/#{File.basename(dest)} (#{in_kb}K -> #{out_kb}K)"
      else
        puts "  would thumb #{rel} -> thumbs/#{rel.sub(EXT, ".#{@format}")}"
      end
      written += 1
    end

    if @apply
      puts "\n#{written} thumbnail(s) written to #{THUMBS_DIR} (#{total_in}K -> #{total_out}K)."
    else
      puts "\n#{written} thumbnail(s) planned."
      puts "DRY-RUN COMPLETE — no files were changed. Re-run with --apply."
    end
  end
end

options = { apply: false, width: 512, quality: 82, format: "webp", png_only: false }
OptionParser.new do |o|
  o.on("--apply") { options[:apply] = true }
  o.on("--width N", Integer) { |n| options[:width] = n }
  o.on("--quality N", Integer) { |n| options[:quality] = n }
  o.on("--format FMT", %w[webp png]) { |f| options[:format] = f }
  o.on("--png-only") { options[:png_only] = true }
end.parse!

TarotThumbnails.new(**options).run
