# frozen_string_literal: true

module Agent
  module Sync
    class Linker
      # Everything one linking run's steps share: where things are, where to
      # report, what has been counted, the two switches, and the selection.
      #
      # @!attribute [r] paths
      #   @return [Paths]
      # @!attribute [r] reporter
      #   @return [Reporter]
      # @!attribute [r] tally
      #   @return [Tally]
      # @!attribute [r] dry_run
      #   @return [Boolean] report what would happen, touch nothing
      # @!attribute [r] force
      #   @return [Boolean] repoint symlinks that point somewhere else
      # @!attribute [r] selection
      #   @return [Selection] which parts the run links: :agents_md is the
      #     instruction links, anything else the shared folders and the gems
      # @!attribute [r] vacated
      #   @return [Array<String>] real paths the copy step moved or removed, or
      #     would have under a dry run
      Context = Data.define(:paths, :reporter, :tally, :dry_run, :force, :selection, :vacated) do
        # @return [String] ~/.agents with every symlink on the way resolved. On
        #   a machine set up the old way ~/.agents is itself a link to a
        #   checkout, so ../../.agents/skills/foo and
        #   ../../github/you/repo/skills/foo name the same directory, and only
        #   the physical path says so.
        def agents_real = File.realpath(paths.agents)

        # File.exist? as the real run sees it. Under a dry run the copy step
        # moved nothing, so a link into its old ~/.agents/config/AGENTS.md
        # still resolves, where the real run finds it dangling and repoints it.
        #
        # @param path [String]
        # @return [Boolean] whether path leads to something the copy step left in place
        def present?(path) = File.exist?(path) && !vacated.include?(File.realpath(path))
      end
    end
  end
end
