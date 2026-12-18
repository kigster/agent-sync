# frozen_string_literal: true

module Agent
  module Sync
    module CLI
      # Brings an installed environment up to date: pulls every source, copies
      # the skills and plugins that changed over the ones in ~/.agents, and
      # relinks. Runs no installer, so nothing new lands on PATH.
      class Refresh < Command
        desc "Pull every source, update skills and plugins in ~/.agents, and relink; runs no installers"

        option :dry_run, type: :boolean, default: false, aliases: ["-n"], desc: "Say what would happen, change nothing"

        # @param dry_run [Boolean]
        # @return [void]
        def call(dry_run:, profile: nil, **)
          paths = paths(profile:)
          Sources.new(paths:, reporter:).refresh(dry_run:)

          # A pulled skill differs from the copy already in ~/.agents, and the
          # copy step leaves existing items alone unless forced.
          Copier.new(paths:, reporter:, dry_run:, force: true, selection: Selection.only(:skills, :plugins)).call
          Linker.new(paths:, reporter:, dry_run:, selection: link_selection(paths)).call
        end

        private

        # Only install moves AGENTS.md from where releases before 3.1 kept it.
        # Until it has, refresh still links the skills and plugins it just
        # copied, and says which command makes the instruction links.
        #
        # @return [Selection]
        def link_selection(paths)
          return Selection.everything if File.file?(paths.agents_md)

          reporter.warn("no #{paths.agents_md} yet: run `agent-sync install --agents-md` to make the instruction links")
          Selection.except(:agents_md)
        end
      end
    end
  end
end
