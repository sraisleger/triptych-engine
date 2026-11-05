#!/usr/bin/env ruby
# frozen_string_literal: true
#
# Renames FLUX-generated tarot card images from timestamped filenames to canonical
# card slugs. Images were generated 2-at-a-time (upright, reversed) per card, lowest
# rank to highest: Fool -> World (MAJOR), Ace -> King (suits).

require "yaml"

class RenameTarotImages
  ROOT = File.expand_path("..", __dir__)
  IMAGES_DIR = File.join(ROOT, "app/assets/images")
  PROMPTS_YML = File.join(ROOT, "data/tarot_prompts.yml")
  SUIT_DIRS = {
    "MAJOR" => "major"
    # "CUPS" => "cups", 
    # "SWORDS" => "swords",
    # "WANDS" => "wands", 
    # "PENTACLES" => "pentacles"
  }.freeze
  GENERATED_NAME = /\A\d+-\d\.webp\z/.freeze

  def self.description
    <<~DESC
      Purpose: rename generated tarot images (e.g. 1793591596-0.webp) to canonical
      card slugs (the_fool.webp, the_fool-rev.webp, ace_of_cups.webp, ...).
      Pairs the sorted files per suit folder: first of each pair = upright,
      second = reversed ("-rev"). Card order comes from data/tarot_prompts.yml.
      Usage: ruby scripts/rename_tarot_images.rb [--apply]
      Safety: dry-run by default; --apply performs renames. Aborts if file counts
      or -0/-1 pair alternation do not match the expected generation pattern.
      Idempotent: already-renamed files are skipped. Renames only, never deletes.
    DESC
  end

  def initialize(apply: false)
    @apply = apply
    @prompts = YAML.unsafe_load_file(PROMPTS_YML)
  end

  def run
    puts self.class.description
    puts @apply ? "MODE: APPLY (renaming for real)\n\n" : "MODE: DRY-RUN (no changes; pass --apply to rename)\n\n"
    any_error = false

    SUIT_DIRS.each do |dir_name, yaml_key|
      cards = @prompts.fetch("cards").fetch(yaml_key.to_s).keys
      dir = File.join(IMAGES_DIR, dir_name)

      generated = Dir.glob("*.webp", base: dir).select { |f| f.match?(GENERATED_NAME) }.sort
      canonical = Dir.glob("*.webp", base: dir).reject { |f| f.match?(GENERATED_NAME) }

      if generated.empty?
        puts "[#{dir_name}] nothing to do (#{canonical.size} already renamed)"
        next
      end

      unless valid_pairs?(generated, cards, dir_name)
        any_error = true
        next
      end

      puts "[#{dir_name}] #{cards.size} cards x 2 = #{generated.size} images, #{canonical.size} already renamed"
      cards.each_with_index do |slug, i|
        plan_rename(dir, generated[2 * i], "#{slug}.webp")
        plan_rename(dir, generated[2 * i + 1], "#{slug}-rev.webp")
      end
      puts
    end

    puts "DRY-RUN COMPLETE — no files were changed. Re-run with --apply." unless @apply
    abort "ABORTED — fix the reported suit(s) before applying." if any_error
  end

  private

  def valid_pairs?(generated, cards, dir_name)
    if generated.size != cards.size * 2
      warn "[#{dir_name}] ERROR: #{generated.size} generated images but #{cards.size} cards require #{cards.size * 2}"
      return false
    end

    generated.each_slice(2).with_index do |(upright, reversed), i|
      unless upright.end_with?("-0.webp") && reversed.end_with?("-1.webp")
        warn "[#{dir_name}] ERROR: pair #{i + 1} does not alternate -0/-1: #{upright}, #{reversed}"
        warn "  (generation order assumption broken — DO NOT apply, investigate filenames first)"
        return false
      end
    end
    true
  end

  def plan_rename(dir, from, to)
    if @apply
      File.rename(File.join(dir, from), File.join(dir, to))
      puts "  renamed: #{from} -> #{to}"
    else
      puts "  would rename: #{from} -> #{to}"
    end
  end
end

RenameTarotImages.new(apply: ARGV.include?("--apply")).run
