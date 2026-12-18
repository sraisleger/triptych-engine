#!/usr/bin/env ruby
# frozen_string_literal: true
# Bulk-generate realm-specific track art on OpenRouter with Muse Image.
#
# Model: meta/muse-image — $0.01/image on OpenRouter.
# Endpoint: POST https://openrouter.ai/api/v1/images
# Response: data[0].b64_json (base64 PNG/WebP bytes).
#
# Prompts live in realm-art-prompts.yaml in the same folder as this script —
# that file is the canonical source of truth (54 prompts: 18 songs x 3 realms,
# wide 16:9, no text; four style clusters per lane, palette locked per lane).
# The Rumination Blues trio was generated in chat and filed as PNGs in
# ./realm-art-openrouter under its slugs, so bulk runs skip those three
# unless --force is given.
#
# Usage:
#   export OPENROUTER_API_KEY="sk-or-..."
#   ruby realm-art-openrouter-bulk.rb --batch meantime --dry-run            # 18, $0.18, no call
#   ruby realm-art-openrouter-bulk.rb --batch blind-love-atheist --dry-run  # 18, $0.18, no call
#   ruby realm-art-openrouter-bulk.rb --batch entropy-and-atrophy           # 18, ~$0.18
#   ruby realm-art-openrouter-bulk.rb --batch all --dry-run                 # 54, $0.54, no call
#   ruby realm-art-openrouter-bulk.rb --only meantime-rumination-blues      # one, ~$0.01
#   ruby realm-art-openrouter-bulk.rb --batch meantime --out ./realm-art-rerun --force
#
# With no --batch and no --only, this prints usage and exits — it never
# defaults to all 54 prompts ($0.54) silently.
# Cost: $0.01 per image. Each lane $0.18, full set $0.54.
# The key is read from the environment only — never put it in this file.
# Requires: Ruby stdlib only (net/http, json, yaml, base64, fileutils, optparse).

require "optparse"
require "yaml"
require "json"
require "net/http"
require "uri"
require "base64"
require "fileutils"

MODEL = "meta/muse-image"
ENDPOINT = "https://openrouter.ai/api/v1/images"
PRICE_PER_IMAGE = 0.01
BATCHES = %w[meantime blind-love-atheist entropy-and-atrophy all].freeze

def load_prompts
  yaml_path = File.join(__dir__, "realm-art-prompts.yaml")
  abort "realm-art-prompts.yaml not found next to this script (looked in #{yaml_path})" unless File.exist?(yaml_path)

  data = YAML.load_file(yaml_path)
  prompts = {}
  (data["prompts"] || []).each do |entry|
    prompts[entry["slug"]] = entry
  end
  [prompts, data["batches"] || {}]
end

def generate(slug, entry, api_key, out_dir, force)
  path = File.join(out_dir, "#{slug}.png")
  if File.exist?(path) && !force
    puts "  skip #{slug}: #{path} already exists (use --force to re-run)"
    return [path, true]
  end

  body = {
    "model" => MODEL,
    "prompt" => entry["prompt"],
    "aspect_ratio" => entry["aspect_ratio"],
    "output_format" => "png",
    "n" => 1
  }
  uri = URI(ENDPOINT)
  last_err = nil

  [1, 2].each do |attempt|
    begin
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = true
      http.read_timeout = 180
      http.open_timeout = 30
      req = Net::HTTP::Post.new(uri)
      req["Authorization"] = "Bearer #{api_key}"
      req["Content-Type"] = "application/json"
      req.body = JSON.generate(body)
      resp = http.request(req)
    rescue StandardError => e # network error: one retry
      last_err = e.message
      sleep 5
      next
    end

    code = resp.code.to_i
    if [429, 500, 502, 503].include?(code) && attempt == 1
      last_err = "HTTP #{code}: #{resp.body.to_s[0, 300]}"
      sleep 10
      next
    end
    unless resp.is_a?(Net::HTTPSuccess)
      puts "  FAIL #{slug}: HTTP #{code}: #{resp.body.to_s[0, 500]}"
      return [nil, false]
    end

    data = JSON.parse(resp.body)
    images = data["data"] || []
    b64 = images[0] && images[0]["b64_json"]
    if b64.nil? || b64.empty?
      puts "  FAIL #{slug}: no b64_json in response: #{resp.body.to_s[0, 500]}"
      return [nil, false]
    end
    File.binwrite(path, Base64.decode64(b64))
    puts format("  saved %s ($%.2f)", path, PRICE_PER_IMAGE)
    return [path, true]
  end

  puts "  FAIL #{slug}: #{last_err}"
  [nil, false]
end

def main
  # Default output is next to this script, not the caller's working
  # directory, so the filed Rumination Blues trio is skipped no matter
  # where the runner is launched from. An explicit --out stays as given.
  options = { batch: nil, only: nil, out: nil, force: false, dry_run: false }

  parser = OptionParser.new do |opts|
    opts.banner = "Usage: ruby realm-art-openrouter-bulk.rb --batch meantime|blind-love-atheist|entropy-and-atrophy|all [options]\n" \
                  "       ruby realm-art-openrouter-bulk.rb --only <slug> [options]"
    opts.on("--batch NAME", BATCHES, "Generate a batch: meantime/blind-love-atheist/entropy-and-atrophy (18, $0.18 each), all (54, $0.54)") { |b| options[:batch] = b }
    opts.on("--only SLUG", "Generate one image only") { |s| options[:only] = s }
    opts.on("--out DIR", "Output folder (default realm-art-openrouter/ next to this script)") { |d| options[:out] = d }
    opts.on("--force", "Re-run even if the output file exists") { options[:force] = true }
    opts.on("--dry-run", "Print prompts and cost; make no API calls") { options[:dry_run] = true }
    opts.on("-h", "--help", "Show this help") { puts opts; exit 0 }
  end
  parser.parse!
  options[:out] ||= File.join(__dir__, "realm-art-openrouter")

  if options[:only].nil? && options[:batch].nil?
    puts parser
    puts "\nNo batch given. Pick one explicitly — meantime/blind-love-atheist/entropy-and-atrophy ($0.18 each),"
    puts "all 54 prompts ($0.54), or --only <slug> for a single image ($0.01). Nothing was generated."
    return 1
  end

  prompts, batches = load_prompts

  if options[:only]
    abort "--only: unknown slug #{options[:only].inspect}" unless prompts.key?(options[:only])

    slugs = [options[:only]]
  elsif options[:batch] == "all"
    slugs = %w[meantime blind-love-atheist entropy-and-atrophy].flat_map { |k| Array(batches[k]) }
  else
    abort "--batch: unknown batch #{options[:batch].inspect} (have #{batches.keys.join(', ')})" unless batches.key?(options[:batch])

    slugs = Array(batches[options[:batch]]).dup
  end

  total = slugs.length * PRICE_PER_IMAGE
  puts format("Model: %s — $%.2f/image", MODEL, PRICE_PER_IMAGE)
  puts format("Images: %s — estimated cost $%.2f", slugs.join(", "), total)

  if options[:dry_run]
    slugs.each do |slug|
      entry = prompts[slug]
      puts "\n--- #{slug} (#{entry['aspect_ratio']}) — #{entry['label']} ---"
      puts entry["prompt"]
    end
    return 0
  end

  api_key = ENV["OPENROUTER_API_KEY"]
  needs_generation = options[:force] || slugs.any? { |slug| !File.exist?(File.join(options[:out], "#{slug}.png")) }
  if needs_generation && (api_key.nil? || api_key.empty?)
    abort "OPENROUTER_API_KEY is not set in the environment."
  end

  FileUtils.mkdir_p(options[:out])
  failed = []
  slugs.each do |slug|
    puts "Generating #{slug} — #{prompts[slug]['label']} ..."
    _, ok = generate(slug, prompts[slug], api_key, options[:out], options[:force])
    failed << slug unless ok
  end
  unless failed.empty?
    puts "\nFailed: #{failed.join(', ')}. Re-run with --only <slug> to retry just those."
    return 1
  end
  puts format("\nDone — %d image(s) in %s, about $%.2f at $0.01/image.", slugs.length, options[:out], total)
  0
end

exit main
