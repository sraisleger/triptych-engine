#!/usr/bin/env ruby
# frozen_string_literal: true
#
# Converts the plain white margin around tarot card PNGs to transparency, in
# bulk, using ImageMagick. Cards whose corners are dark (no white margin) are
# detected automatically and left untouched.

require "fileutils"
require "optparse"
require "tmpdir"

class TarotWhiteToAlpha
  ROOT = File.expand_path("..", __dir__)
  IMAGES_DIR = File.join(ROOT, "app/assets/images/tarot")
  BACKUP_DIR = File.join(ROOT, "app/assets/images/tarot_originals")

  # Below this fraction of transparent pixels the card is assumed to have had
  # no white margin at all -> original file is kept.
  MIN_TRANSPARENT_FRACTION = 0.002
  # Above this fraction the flood fill probably leaked through the card frame
  # into the artwork -> file is still written but flagged for eyeballing.
  LEAK_WARN_FRACTION = 0.60

  def self.description
    <<~DESC
      Purpose: turn the white border outside each tarot card's frame into
      transparency so cards sit cleanly on colored backgrounds. Works by adding
      a 1px white border, flood-filling near-white from the corner (within
      --fuzz), shaving the border back off, trimming the now-transparent
      margin, then lightly feathering the alpha edge. Only connected white is
      removed, so white areas inside the card frame are preserved.
      Usage: ruby scripts/tarot_white_to_alpha.rb [--apply] [--fuzz N] [--keep-margin] [--no-backup] [--dir PATH]
      Safety: dry-run by default; --apply rewrites PNGs in place. Originals are
      copied to app/assets/images/tarot_originals/ before the first overwrite
      (existing backups are never clobbered; --no-backup disables). Files that
      gain no transparency are left alone. PNGs only; other formats skipped.
      Requires ImageMagick 6 (`convert`).
    DESC
  end

  def initialize(apply: false, fuzz: 18, trim: true, backup: true, dir: IMAGES_DIR)
    @apply = apply
    @fuzz = fuzz
    @trim = trim
    @backup = backup
    @dir = dir
  end

  def run
    puts self.class.description
    puts @apply ? "MODE: APPLY (rewriting PNGs in place)\n\n" : "MODE: DRY-RUN (no changes; pass --apply to convert)\n\n"
    abort "ERROR: `convert` (ImageMagick) not found on PATH." unless system("convert", "-version", out: File::NULL)

    files = Dir.glob(File.join(@dir, "**", "*.png")).sort
    puts "#{files.size} PNG(s) under #{@dir}\n\n"

    converted = skipped = leaked = 0
    files.each do |src|
      rel = src.delete_prefix("#{ROOT}/")
      Dir.mktmpdir do |tmp|
        out = File.join(tmp, "out.png")
        convert(src, out)
        fraction = transparent_fraction(out)

        if fraction < MIN_TRANSPARENT_FRACTION
          puts "  skip    #{rel} (no white margin detected)"
          skipped += 1
        else
          flag = fraction > LEAK_WARN_FRACTION ? "  <-- CHECK: #{(fraction * 100).round}% transparent, fill may have leaked into the art" : ""
          if @apply
            backup(src)
            FileUtils.cp(out, src)
            puts "  alpha   #{rel} (#{(fraction * 100).round(1)}% transparent)#{flag}"
          else
            puts "  would convert #{rel} (#{(fraction * 100).round(1)}% transparent)#{flag}"
          end
          converted += 1
          leaked += 1 if fraction > LEAK_WARN_FRACTION
        end
      end
    end

    puts "\n#{converted} to convert, #{skipped} skipped, #{leaked} flagged for review."
    puts "DRY-RUN COMPLETE — no files were changed. Re-run with --apply." unless @apply
  end

  private

  def convert(src, out)
    args = ["convert", src, "-alpha", "set", "-bordercolor", "white", "-border", "1x1",
            "-fuzz", "#{@fuzz}%", "-fill", "none", "-floodfill", "+0+0", "white",
            "-shave", "1x1"]
    args += ["-trim", "+repage"] if @trim
    args += ["-channel", "A", "-blur", "0x0.8", "-level", "20%,80%", "+channel",
             "-strip", out]
    system(*args, exception: true)
  end

  def transparent_fraction(path)
    `convert #{shellesc(path)} -alpha extract -format "%[fx:1-mean]" info:`.to_f
  end

  def shellesc(path) = "'#{path.gsub("'", "'\\\\''")}'"

  def backup(src)
    return unless @backup

    dest = File.join(BACKUP_DIR, src.delete_prefix("#{IMAGES_DIR}/"))
    return if File.exist?(dest)

    FileUtils.mkdir_p(File.dirname(dest))
    FileUtils.cp(src, dest)
  end
end

options = { apply: false, fuzz: 18, trim: true, backup: true, dir: TarotWhiteToAlpha::IMAGES_DIR }
OptionParser.new do |o|
  o.on("--apply") { options[:apply] = true }
  o.on("--fuzz N", Integer) { |n| options[:fuzz] = n }
  o.on("--keep-margin") { options[:trim] = false }
  o.on("--no-backup") { options[:backup] = false }
  o.on("--dir PATH") { |p| options[:dir] = File.expand_path(p) }
end.parse!

TarotWhiteToAlpha.new(**options).run
