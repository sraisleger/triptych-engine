#!/usr/bin/env ruby
# frozen_string_literal: true

# Strips console.log / console.debug statements from JavaScript files.
#
# Purpose: remove dev console noise from the musicwall engine JS during the
# 2026-10-04 cleanup pass (see engines/musicwall/PUNCHLIST.md §2).
#
# Usage:   ruby scripts/strip_console_noise.rb [paths...]
#           (defaults to engines/musicwall/app/javascript)
# Safety:   MUTATES files in place. Keeps console.error / console.warn /
#           console.info lines untouched. Only removes statements that begin
#           the line with console.log( or console.debug( and scans parens to
#           statement end, so multi-line calls are handled. Always review the
#           diff and run `node --check` on modified files afterwards.

require "fileutils"

class ConsoleNoiseStripper
  def self.description
    "Removes console.log/console.debug statements from JS files in place."
  end

  CONSOLE_NOISE = /\A\s*console\.(log|debug)\s*\(/

  def initialize(paths)
    @paths = paths
    @report = []
  end

  def run
    files.each { |f| process(f) }
    print_report
  end

  private

  def files
    @paths.flat_map do |p|
      if File.directory?(p)
        Dir.glob(File.join(p, "**", "*.js")).sort
      else
        Array(p)
      end
    end.uniq
  end

  def process(file)
    lines = File.readlines(file)
    out = []
    removed = 0
    i = 0

    while i < lines.length
      if lines[i] =~ CONSOLE_NOISE
        depth = 0
        started = false

        while i < lines.length
          lines[i].each_char do |ch|
            depth += 1 if ch == "("
            depth -= 1 if ch == ")"
            started = true if depth > 0
          end
          removed += 1
          i += 1
          break if started && depth <= 0
        end
      else
        out << lines[i]
        i += 1
      end
    end

    if removed.positive?
      File.write(file, out.join)
      @report << [file, removed]
    end
  end

  def print_report
    total = @report.sum { |_, n| n }
    @report.each { |file, n| puts format("%4d  %s", n, file) }
    puts "----"
    puts "Removed #{total} statement(s) across #{@report.size} file(s)."
  end
end

paths = ARGV.empty? ? ["engines/musicwall/app/javascript"] : ARGV
ConsoleNoiseStripper.new(paths).run
