module WritersRoom
  module Engines
    module Tarot
      module StaticStorylines
        extend self

        STORYLINES = {
          'The Fool' => {
            title: 'The Threshold',
            setting: 'A crossroads at dawn, mist obscuring the path ahead',
            characters: [
              { name: 'Wanderer', archetype: 'The Fool', card: 'The Fool' },
              { name: 'Guardian', archetype: 'The Hermit', card: 'The Hermit' }
            ],
            conflict: 'The Wanderer must leave everything familiar behind, but the Guardian warns of unseen dangers',
            resolution_paths: [
              {
                condition: :aligned,
                narrative: 'The Wanderer steps forward with trust, finding the path reveals itself step by step',
                environment: { weather: %w[misty calm], time: %i[dawn spring], placement: :EXT },
                subtext: 'The fear of the unknown is the shadow of possibility'
              },
              {
                condition: :orthogonal,
                narrative: 'The Wanderer hesitates, caught between the Guardian\'s warning and an inner calling',
                environment: { weather: %w[overcast still], time: %i[dawn autumn], placement: :EXT },
                subtext: 'Hesitation is the soul measuring the weight of change'
              },
              {
                condition: :opposed,
                narrative: 'The Wanderer leaps against the Guardian\'s protests, discovering the cliff edge too late',
                environment: { weather: %w[stormy wild], time: %i[dawn winter], placement: :EXT },
                subtext: 'Recklessness is the shadow of courage when wisdom is ignored'
              }
            ]
          },
          'The Magician' => {
            title: 'The Instrument',
            setting: 'A workshop filled with tools, each representing a different element',
            characters: [
              { name: 'Artisan', archetype: 'The Magician', card: 'The Magician' },
              { name: 'Apprentice', archetype: 'The Page of Wands', card: 'Page of Wands' }
            ],
            conflict: 'The Artisan possesses power but must choose how to wield it — creation or manipulation',
            resolution_paths: [
              {
                condition: :aligned,
                narrative: 'The Artisan channels all four elements into a single unified creation',
                environment: { weather: %w[clear charged], time: %i[noon summer], placement: :INT },
                subtext: 'True power flows through alignment of intention and capability'
              },
              {
                condition: :orthogonal,
                narrative: 'The Artisan struggles with the Apprentice\'s desire to use power prematurely',
                environment: { weather: %w[humid tense], time: %i[afternoon summer], placement: :INT },
                subtext: 'The teacher\'s shadow is the fear of being surpassed'
              },
              {
                condition: :opposed,
                narrative: 'The Artisan\'s creation turns against them as the Apprentice misuses the tools',
                environment: { weather: %w[electric unstable], time: %i[night summer], placement: :INT },
                subtext: 'Power without wisdom creates monsters from tools'
              }
            ]
          },
          'The High Priestess' => {
            title: 'The Veil',
            setting: 'A temple between two pillars, one dark and one light',
            characters: [
              { name: 'Seeker', archetype: 'The High Priestess', card: 'The High Priestess' },
              { name: 'Skeptic', archetype: 'The King of Swords', card: 'King of Swords' }
            ],
            conflict: 'The Seeker accesses hidden knowledge the Skeptic refuses to acknowledge',
            resolution_paths: [
              {
                condition: :aligned,
                narrative: 'The Seeker and Skeptic merge intuition with logic, discovering a deeper truth',
                environment: { weather: %w[moonlit serene], time: %i[night autumn], placement: :INT },
                subtext: 'Wisdom lives where knowing and not-knowing meet'
              },
              {
                condition: :orthogonal,
                narrative: 'The Seeker glimpses behind the veil but cannot translate what they find',
                environment: { weather: %w[foggy mysterious], time: %i[dusk autumn], placement: :INT },
                subtext: 'Some truths resist language and must be felt'
              },
              {
                condition: :opposed,
                narrative: 'The Skeptic tears the veil, finding only emptiness — or so they believe',
                environment: { weather: %w[cold dark], time: %i[night winter], placement: :INT },
                subtext: 'The rational mind fears what it cannot measure'
              }
            ]
          },
          'The Empress' => {
            title: 'The Garden',
            setting: 'A lush garden overflowing with life, growth, and abundance',
            characters: [
              { name: 'Caretaker', archetype: 'The Empress', card: 'The Empress' },
              { name: 'Stranger', archetype: 'The Knight of Pentacles', card: 'Knight of Pentacles' }
            ],
            conflict: 'The Caretaker must decide whether to welcome the Stranger into the garden or protect its borders',
            resolution_paths: [
              {
                condition: :aligned,
                narrative: 'The Stranger enters and the garden flourishes with new diversity',
                environment: { weather: %w[warm gentle], time: %i[afternoon spring], placement: :EXT },
                subtext: 'Abundance multiplies when shared'
              },
              {
                condition: :orthogonal,
                narrative: 'The Stranger brings seeds from elsewhere, creating unexpected cross-pollination',
                environment: { weather: %w[breezy mild], time: %i[afternoon spring], placement: :EXT },
                subtext: 'Growth requires accepting the unfamiliar'
              },
              {
                condition: :opposed,
                narrative: 'The garden walls are breached and the Caretaker must fight to restore balance',
                environment: { weather: %w[stormy flooding], time: %i[afternoon spring], placement: :EXT },
                subtext: 'Overprotection starves the soil it claims to save'
              }
            ]
          },
          'The Emperor' => {
            title: 'The Throne',
            setting: 'A citadel of stone, ordered and imposing',
            characters: [
              { name: 'Ruler', archetype: 'The Emperor', card: 'The Emperor' },
              { name: 'Rebel', archetype: 'The Knight of Swords', card: 'Knight of Swords' }
            ],
            conflict: 'The Ruler\'s order is challenged by the Rebel\'s demand for freedom',
            resolution_paths: [
              {
                condition: :aligned,
                narrative: 'The Ruler incorporates the Rebel\'s energy into a new structure',
                environment: { weather: %w[clear commanding], time: %i[morning winter], placement: :EXT },
                subtext: 'True authority adapts rather than calcifies'
              },
              {
                condition: :orthogonal,
                narrative: 'The Rebel is offered a seat at the table but must accept the weight of governance',
                environment: { weather: %w[overcast rigid], time: %i[afternoon winter], placement: :INT },
                subtext: 'Freedom without structure dissipates into chaos'
              },
              {
                condition: :opposed,
                narrative: 'The citadel falls and both must build something new from the ruins',
                environment: { weather: %w[stormy destructive], time: %i[night winter], placement: :EXT },
                subtext: 'Every throne is temporary; every revolution becomes a new order'
              }
            ]
          }
        }.freeze

        def match?(player_card_name)
          STORYLINES.key?(player_card_name)
        end

        def storyline_for(player_card_name, alignment = nil)
          storyline = STORYLINES[player_card_name]
          return nil unless storyline

          path = storyline[:resolution_paths].find { |p| p[:condition] == alignment }
          path ||= storyline[:resolution_paths].first

          {
            **storyline,
            selected_path: path,
            alignment: alignment
          }
        end

        def available_starting_cards
          STORYLINES.keys
        end

        def storyline_count
          STORYLINES.size
        end
      end
    end
  end
end
