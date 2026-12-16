# frozen_string_literal: true

module Agent
  module Sync
    class Copier
      # What goes into ~/.agents, and under which name.
      #
      # The names reproduce the layout Linker expects: AGENTS.md lands at the
      # top of ~/.agents, where every agent's instruction link points. Each row
      # names the {Selection} part it belongs to.
      module Table
        module_function

        # @param paths [Paths]
        # @return [Array<Entry, Bundle>] every row, in the order they are copied
        def for(paths)
          [
            Entry.new(label: "AGENTS.md", source: paths.agents_md_source, part: :agents_md),
            Entry.new(label: "context", source: File.join(paths.resources, "context")),
            Entry.new(label: "skills", source: paths.skills, generated: true, part: :skills),
            Entry.new(label: "plugins", source: paths.plugins, generated: true, part: :plugins),
            Bundle.new(label: "bin", files: bin_files(paths))
          ]
        end

        # The scripts that belong on PATH: whatever resources/bin holds, plus
        # pr-review-labels, which stays in exe/ because the gem runs it too.
        #
        # @param paths [Paths]
        # @return [Array<String>]
        def bin_files(paths)
          scripts = Dir.glob(File.join(paths.resources, "bin", "*"))
          scripts + [File.join(File.dirname(paths.resources), "exe", "pr-review-labels")]
        end
      end
    end
  end
end
