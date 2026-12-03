# frozen_string_literal: true

require "digest"

module Triptych
  module Lyrics
    # Deterministic zero-LLM prosody, tokenization, rhyme-tail normalization,
    # and gendered pronoun/noun role detector. Runs in <5ms per song so editing
    # never blocks on or bills an external LLM call.
    module Prosody
      GENDER_PAIRS = {
        "he" => { role: "masc", fem: "she", neutral: "they" },
        "him" => { role: "masc", fem: "her", neutral: "them" },
        "his" => { role: "masc", fem: "her", neutral: "their" },
        "himself" => { role: "masc", fem: "herself", neutral: "themself" },
        "he's" => { role: "masc", fem: "she's", neutral: "they're" },
        "he'd" => { role: "masc", fem: "she'd", neutral: "they'd" },
        "he'll" => { role: "masc", fem: "she'll", neutral: "they'll" },
        "boy" => { role: "masc", fem: "girl", neutral: "kid" },
        "boys" => { role: "masc", fem: "girls", neutral: "kids" },
        "man" => { role: "masc", fem: "woman", neutral: "one" },
        "men" => { role: "masc", fem: "women", neutral: "ones" },
        "king" => { role: "masc", fem: "queen", neutral: "crown" },
        "prince" => { role: "masc", fem: "princess", neutral: "heir" },
        "brother" => { role: "masc", fem: "sister", neutral: "kin" },
        "son" => { role: "masc", fem: "daughter", neutral: "child" },
        "father" => { role: "masc", fem: "mother", neutral: "parent" },
        "husband" => { role: "masc", fem: "wife", neutral: "partner" },
        "boyfriend" => { role: "masc", fem: "girlfriend", neutral: "lover" },
        "lord" => { role: "masc", fem: "lady", neutral: "liege" },
        "she" => { role: "fem", masc: "he", neutral: "they" },
        "her" => { role: "fem", masc: "him", neutral: "them" },
        "hers" => { role: "fem", masc: "his", neutral: "theirs" },
        "herself" => { role: "fem", masc: "himself", neutral: "themself" },
        "she's" => { role: "fem", masc: "he's", neutral: "they're" },
        "she'd" => { role: "fem", masc: "he'd", neutral: "they'd" },
        "she'll" => { role: "fem", masc: "he'll", neutral: "they'll" },
        "girl" => { role: "fem", masc: "boy", neutral: "kid" },
        "girls" => { role: "fem", masc: "boys", neutral: "kids" },
        "woman" => { role: "fem", masc: "man", neutral: "one" },
        "women" => { role: "fem", masc: "men", neutral: "ones" },
        "queen" => { role: "fem", masc: "king", neutral: "crown" },
        "princess" => { role: "fem", masc: "prince", neutral: "heir" },
        "sister" => { role: "fem", masc: "brother", neutral: "kin" },
        "daughter" => { role: "fem", masc: "son", neutral: "child" },
        "mother" => { role: "fem", masc: "father", neutral: "parent" },
        "wife" => { role: "fem", masc: "husband", neutral: "partner" },
        "girlfriend" => { role: "fem", masc: "boyfriend", neutral: "lover" },
        "lady" => { role: "fem", masc: "lord", neutral: "liege" }
      }.freeze

      STOPWORDS = %w[
        a an the and or but in on at to for of with by from up into over after
        i me my we us our you your it its they them their is am are was were be
        been have has had do does did will would can could should may might must
        that this these those not no so as if when where while
      ].to_h { |w| [w, true] }.freeze

      ORTHO_RHYME_NORMALIZATIONS = [
        [/igh(t|ts)?\z/, 'ay\1'],
        [/([^aeiou])ite(s)?\z/, '\1ayt\2'],
        [/ign(s)?\z/, 'i_n\1'],
        [/eigh(t|ts)?\z/, 'ey\1'],
        [/ough\z/, "ow"],
        [/(ee|ea|ie)(s|d|r|n|l|m|t)?\z/, 'ii\2'],
        [/([^aeiou])y\z/, '\1ii'],
        [/(ow|ou)(n|nd|t|r|d|s)?\z/, 'aw\2'],
        [/(oo|ew|ue)(n|m|t|l|d|s)?\z/, 'uu\2'],
        [/([aeiou])([^aeiou]+)e\z/, '\1_\2']
      ].freeze

      module_function

      def text_hash(str)
        Digest::SHA256.hexdigest(str.to_s.strip.downcase.gsub(/\s+/, " "))[0, 16]
      end

      def normalize_stem(token)
        token.to_s.downcase.gsub(/\A[^a-z0-9']+|[^a-z0-9']+\z/, "")
      end

      def tokenize_line(line_text)
        tokens = []
        line_text.to_s.scan(/\S+/) do |surface|
          char_start = Regexp.last_match.begin(0)
          char_end = Regexp.last_match.end(0)
          stem = normalize_stem(surface)
          next if stem.empty? && surface !~ /\[_+|\.{3,}\]/

          gender = gender_info(stem)
          tokens << {
            surface: surface,
            stem: stem.empty? ? surface : stem,
            char_start: char_start,
            char_end: char_end,
            syllables: stem.empty? ? 1 : count_syllables(stem),
            rhyme_tail: stem.empty? ? nil : rhyme_tail(stem),
            gender_role: gender&.dig(:role),
            gender_counterparts: gender ? gender.except(:role) : nil,
            is_blank_slot: surface.include?("[_") || surface == "___"
          }
        end
        tokens
      end

      def count_syllables(word)
        w = word.to_s.downcase.gsub(/[^a-z]/, "")
        return 0 if w.empty?
        return 1 if w.length <= 3

        # Handle silent final -e, except syllabic -le (e.g. cradle, table)
        if w.end_with?("e") && !w.end_with?("le")
          w = w[0...-1]
        elsif w =~ /[^aeiouy]le\z/
          # keep syllabic -le
        end

        # Past-tense -ed is silent unless preceded by t or d
        w = w[0...-2] if w.length > 4 && w.end_with?("ed") && w !~ /[td]ed\z/
        # Plural -es is silent unless preceded by s, z, x, ch, sh, g, c
        w = w[0...-2] if w.length > 4 && w.end_with?("es") && w !~ /(ss|zz|x|ch|sh|[cg])es\z/

        groups = w.scan(/[aeiouy]+/).size
        [groups, 1].max
      end

      def rhyme_tail(word)
        w = word.to_s.downcase.gsub(/[^a-z]/, "")
        return nil if w.length < 2

        norm = w.dup
        ORTHO_RHYME_NORMALIZATIONS.each { |pat, rep| norm.sub!(pat, rep) }

        if (m = norm.match(/([aeiouy_]+[a-z_]*)\z/))
          m[1]
        else
          norm[-2, 2]
        end
      end

      def gender_info(stem)
        GENDER_PAIRS[stem.to_s.downcase]
      end

      def infer_section_kind(header_text)
        h = header_text.to_s.downcase
        case h
        when /\bpre[-\s]?chorus\b/ then "pre_chorus"
        when /\bchorus\b/          then "chorus"
        when /\bhook\b/            then "hook"
        when /\bbridge\b/          then "bridge"
        when /\bintro\b/           then "intro"
        when /\boutro\b/           then "outro"
        when /\bcoda\b/            then "coda"
        when /\binterlude|solo|instrumental\b/ then "interlude"
        when /\brefrain\b/         then "refrain"
        else "verse"
        end
      end

      # Assigns A, B, C... rhyme keys to lines within a section based on their
      # final word's normalized rhyme tail.
      def assign_rhyme_keys(lines_data)
        tail_to_letter = {}
        next_ord = "A".ord

        lines_data.map do |ld|
          tail = ld[:end_rhyme_tail]
          if tail.nil? || tail.empty?
            ld.merge(rhyme_key: nil)
          else
            letter = tail_to_letter[tail]
            unless letter
              letter = next_ord <= "Z".ord ? next_ord.chr : "Z#{next_ord - 'Z'.ord}"
              tail_to_letter[tail] = letter
              next_ord += 1
            end
            ld.merge(rhyme_key: letter)
          end
        end
      end
    end
  end
end
