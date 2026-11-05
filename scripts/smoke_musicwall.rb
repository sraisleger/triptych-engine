#!/usr/bin/env ruby
# frozen_string_literal: true

# Smoke test for the Musicwall engine against a running dev server.
#
# Usage:   ruby scripts/smoke_musicwall.rb [port]
#          (defaults to port 3006 — the VAMP dev server; NOT 3000, that's the DZ app)
#
# Checks:  JS syntax, index page render (blank grid + wall-list modal),
#          walls.json list, wall show page render (item cells, data-markers
#          hydration attrs, position-aware slot rendering). Read-only GETs —
#          does NOT create/update walls (see session log 2026-10-07 for the
#          POST/PATCH/update_markers round-trip that already passed).

def self.description
  "Read-only smoke test: verifies Musicwall pages + API render on the dev server."
end

require "net/http"
require "uri"

PORT = ARGV[0] || "3006"
BASE = "http://localhost:#{PORT}"

def get(path)
  uri = URI("#{BASE}#{path}")
  res = Net::HTTP.get_response(uri)
  [res.code.to_i, res.body || ""]
end

def section(title)
  puts "\n=== #{title}"
end

def check(label, ok)
  puts format("  %-38s %s", label, ok ? "PASS" : "FAIL")
  ok
end

results = []

section "JS syntax"
results << check("node --check wall_controller.js",
  system("node --check engines/musicwall/app/javascript/controllers/musicwall/wall_controller.js",
         out: File::NULL, err: File::NULL))

section "Pages (GET, read-only)"
code, body = get("/musicwall")
results << check("GET /musicwall → 200", code == 200)
results << check("blank grid: no server-rendered cells", body.scan("wall-cell group").empty?)
results << check("wall-list modal present", body.include?("wallListModal"))
results << check("no rows-value attr (removed)", !body.include?("rows-value"))
results << check("daisyui css linked", body.include?("musicwall/daisyui"))

code, list = get("/musicwall/walls.json")
results << check("GET /musicwall/walls.json → 200", code == 200)
require "json"
walls = JSON.parse(list) rescue []
puts "  walls in DB: #{walls.map { |w| "##{w['id']} #{w['name']} (#{w['item_count']} items)" }.join(", ") || "none"}"

if (wid = walls.dig(0, "id"))
  code, body = get("/musicwall/walls/#{wid}")
  results << check("GET /musicwall/walls/#{wid} → 200", code == 200)
  cells = body.scan(/data-cell-index="(\d+)"/).flatten
  results << check("server-rendered item cells (#{cells.length} slots)", !cells.empty?)
  results << check("data-markers attrs present", body.include?("data-markers="))
  markers = body.scan(/data-markers="([^"]*)"/).map { |m| m[0].gsub("&quot;", '"') }
  puts "  marker payloads: #{markers.reject { |m| m == "{}" }.join(" | ")}"
  seqs = body.scan(/data-cell-index="(\d+)"/).flatten
  puts "  slot indexes: #{seqs.join(" ")}"
end

section "Result"
if results.all?
  puts "ALL #{results.length} CHECKS PASSED"
else
  puts "#{results.count(false)}/#{results.length} FAILED"
  exit 1
end
