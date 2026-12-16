# frozen_string_literal: true

require "fileutils"

module Agent
  module Sync
    class Copier
      # Carries the instructions over from where an install before 3.1 put
      # them, ~/.agents/config/AGENTS.md, to ~/.agents/AGENTS.md, before the
      # copy runs. The link step then makes the old path a link to the new one.
      #
      # It never destroys an edit. It removes the old file only when the same
      # text is already safe elsewhere (the shipped file, or an identical
      # ~/.agents/AGENTS.md), moves it when the new path is free, and otherwise
      # leaves it where it is: as a conflict, or, under --overwrite, for the
      # link step to save aside with a dated name.
      #
      # Whatever it moves or removes it records in {#moves}, under a dry run
      # too, so the link step can preview the links into either path as the
      # real run will find them.
      class Carryover
        # How the old file is named in the report.
        LABEL = "config/AGENTS.md"
        private_constant :LABEL

        # @param paths [Paths]
        # @param reporter [Reporter]
        # @param dry_run [Boolean]
        # @param force [Boolean]
        def initialize(paths:, reporter:, dry_run:, force:)
          @paths = paths
          @reporter = reporter
          @dry_run = dry_run
          @force = force
          @moves = Moves.none
        end

        # @return [Moves] what the last {#call} moved or removed, or would have
        #   under a dry run
        attr_reader :moves

        # @return [Summary] one conflict when the old file had to stay, else zero
        def call
          @moves = Moves.none
          return Summary.zero unless File.file?(legacy) && !File.symlink?(legacy)
          return from_link if File.symlink?(target)
          return into_free_place unless File.exist?(target)
          return remove("matches AGENTS.md") if same?(target)

          differs
        end

        private

        # @return [Paths]
        attr_reader :paths

        # @return [Reporter]
        attr_reader :reporter

        # @return [Boolean]
        attr_reader :dry_run

        # @return [Boolean]
        attr_reader :force

        # @return [String] ~/.agents/config/AGENTS.md
        def legacy = paths.legacy_agents_md

        # @return [String] ~/.agents/AGENTS.md
        def target = paths.agents_md

        # ~/.agents/AGENTS.md is a link, which is never a second copy: one that
        # resolves to the old file (made by hand) or to nothing is replaced by
        # the old file itself; one that leads elsewhere is a conflict.
        #
        # @return [Summary]
        def from_link
          return differs if File.exist?(target) && !File.identical?(legacy, target)

          what = File.exist?(target) ? "a link to #{LABEL}" : "a dangling link"
          vacate(to: target)
          unless dry_run
            FileUtils.rm(target)
            FileUtils.mv(legacy, target)
          end
          reporter.ok("AGENTS.md was #{what}, moved #{LABEL} into its place")
          Summary.zero
        end

        # @return [Summary]
        def differs
          return aside("differs from AGENTS.md") if force

          reporter.warn("#{LABEL} differs from AGENTS.md, left in place; pass --overwrite to save it aside and link it")
          Summary.zero.with(conflicts: 1)
        end

        # ~/.agents/AGENTS.md is not there yet: the shipped text needs no
        # saving, an edited one moves, unless --overwrite asked for the shipped
        # text, in which case the link step saves the edited one aside.
        #
        # @return [Summary]
        def into_free_place
          return remove("matches the shipped AGENTS.md") if same?(paths.agents_md_source)
          return aside("holds edits") if force

          vacate(to: target)
          FileUtils.mv(legacy, target) unless dry_run
          reporter.ok("#{LABEL} moved to AGENTS.md")
          Summary.zero
        end

        # Under --overwrite the old file stays for the link step, which moves a
        # real file aside with a dated name before it links.
        #
        # @param why [String]
        # @return [Summary]
        def aside(why)
          reporter.warn("#{LABEL} #{why}, the link step saves it aside")
          Summary.zero
        end

        # @param why [String]
        # @return [Summary]
        def remove(why)
          vacate
          FileUtils.rm(legacy) unless dry_run
          reporter.note("#{LABEL} #{why}, removed")
          Summary.zero
        end

        # Records the old file as moved to, or with no to, removed.
        #
        # @param to [String, nil]
        # @return [void]
        def vacate(to: nil)
          @moves = moves.with(from: legacy, to:)
        end

        # @param other [String]
        # @return [Boolean] whether other is a separate file holding the old
        #   file's bytes; the old file itself, reached some other way, is not
        def same?(other) = File.file?(other) && !File.identical?(legacy, other) && FileUtils.compare_file(legacy, other)
      end
    end
  end
end
