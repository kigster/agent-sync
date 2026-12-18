# frozen_string_literal: true

module Agent
  module Sync
    class Copier
      # Merges two Markdown documents by heading: the second is appended to
      # the first, and any section of the first whose heading the second
      # repeats is removed, with its subsections. Headings inside fenced code
      # blocks are text, not headings.
      #
      # @example
      #   Agent::Sync::Copier::Sections.merge("# A\n## Tone\nterse\n", "## Tone\nwarm\n")
      #   #=> ["# A\n\n## Tone\nwarm\n", ["Tone"]]
      module Sections
        # @return [Regexp] an ATX heading: its hashes and its text
        HEADING = /\A(?<hashes>\#{1,6})\s+(?<title>.+?)\s*#*\s*\z/

        # @return [Regexp] the line that opens or closes a fenced code block
        FENCE = /\A\s*(```|~~~)/

        module_function

        # @param base [String] the generic document
        # @param additions [String] the document whose sections win
        # @return [Array(String, Array<String>)] the merged text, and the headings it replaced, in order
        def merge(base, additions)
          wanted = headings(additions.lines).map { it[:title] }
          lines = base.lines
          replaced = []
          headings(lines).reverse_each do |heading|
            next unless wanted.include?(heading[:title])

            replaced.unshift(heading[:title])
            lines.slice!(heading[:index]...section_end(lines, heading))
          end
          [join(lines.join, additions), replaced.uniq]
        end

        # @param lines [Array<String>]
        # @return [Array<Hash>] each heading's line index, level and title
        def headings(lines)
          fenced = false
          lines.each_with_index.filter_map do |line, index|
            fenced = !fenced if line.match?(FENCE)
            match = !fenced && HEADING.match(line.chomp)
            { index:, level: match[:hashes].size, title: match[:title] } if match
          end
        end

        # @param lines [Array<String>]
        # @param heading [Hash]
        # @return [Integer] the index of the first line past the section
        def section_end(lines, heading)
          later = headings(lines).find { it[:index] > heading[:index] && it[:level] <= heading[:level] }
          later ? later[:index] : lines.size
        end

        # @param first [String]
        # @param second [String]
        # @return [String] both, one blank line apart, ending in a newline;
        #   the first alone when the second is blank
        def join(first, second)
          return "#{first.rstrip}\n" if second.strip.empty?

          "#{first.rstrip}\n\n#{second.strip}\n"
        end
      end
    end
  end
end
