# frozen_string_literal: true

require "fileutils"

module Agent
  module Sync
    class Copier
      # Installs one copy-table row into ~/.agents and counts what it did. It
      # decides between four outcomes: nothing to copy, new
      # items only, a refusal, or a whole replacement.
      class Placer
        # @param agents [String] the ~/.agents directory
        # @param reporter [Reporter]
        # @param dry_run [Boolean]
        # @param force [Boolean]
        # @param provenance [Provenance] what earlier runs copied into skills/ and plugins/
        def initialize(agents:, reporter:, dry_run:, force:, provenance:)
          @provenance = provenance
          @agents = agents
          @reporter = reporter
          @dry_run = dry_run
          @force = force
        end

        # @param entry [Entry, Bundle, Instructions]
        # @return [Summary] what this one row added to the run
        # @raise [Error] when a file cannot be copied
        def call(entry)
          target = File.join(agents, entry.label)
          return absent(entry) unless entry.present?

          retire(entry, target) + place(entry, target)
        end

        private

        # @return [Provenance]
        attr_reader :provenance

        # @return [String]
        attr_reader :agents

        # @return [Reporter]
        attr_reader :reporter

        # @return [Boolean]
        attr_reader :dry_run

        # @return [Boolean]
        attr_reader :force

        # @param entry [Entry, Bundle, Instructions]
        # @param target [String]
        # @return [Summary]
        def place(entry, target)
          # A folder of skills, commands or bundles is a set of independent
          # items, so one that is already installed still takes what it lacks.
          return new_items(entry, target) if merge?(entry, target)
          return current(entry) if current?(entry, target) && !force
          return conflict(entry) if File.exist?(target) && !force && !ours?(entry, target)

          replace(entry, target)
        end

        # @param entry [Entry, Bundle, Instructions]
        # @param target [String]
        # @return [Boolean] whether a single file is installed and already says what it would be replaced with
        def current?(entry, target)
          !entry.directory? && File.file?(target) && !File.symlink?(target) && File.read(target) == entry.text
        end

        # The composed AGENTS.md changes whenever the profile's half does, and
        # a file still exactly as an earlier run wrote it holds nobody's edits,
        # so it is brought up to date without --overwrite.
        #
        # @param entry [Entry, Bundle, Instructions]
        # @param target [String]
        # @return [Boolean]
        def ours?(entry, target)
          !entry.directory? && File.file?(target) && !File.symlink?(target) && provenance.unchanged?(entry.label, target)
        end

        # @param entry [Entry, Bundle, Instructions]
        # @return [Summary]
        def current(entry)
          reporter.note("#{entry.label} #{dim("already up to date")}")
          Summary.zero.with(existing: 1)
        end

        # Takes back what an earlier run copied and the work directory no
        # longer has: a source the profile removed, or a skill it filtered out.
        # Only a generated row is reconciled, since only those are rebuilt from
        # the profile on every run.
        #
        # @param entry [Entry, Bundle, Instructions]
        # @param target [String]
        # @return [Summary]
        def retire(entry, target)
          return Summary.zero unless entry.generated? && File.directory?(target) && !File.symlink?(target)

          wanted = entry.items.map { File.basename(it) }
          provenance.retired(entry.label, wanted).sum(Summary.zero) { retire_item(entry.label, File.join(target, it)) }
        end

        # @param label [String]
        # @param path [String] one recorded item under ~/.agents/label
        # @return [Summary]
        def retire_item(label, path)
          name = File.basename(path)
          summary = Summary.zero
          if provenance.unchanged?(label, path)
            FileUtils.rm_rf(path) unless dry_run
            reporter.ok("#{label}/#{name} #{dim("removed: the profile no longer installs it")}")
            summary = summary.with(removed: 1)
          elsif File.exist?(path) || File.symlink?(path)
            reporter.warn("#{label}/#{name} is no longer installed but was edited after agent-sync copied it, left alone")
          end
          provenance.forget(label, name)
          summary
        end

        # @param entry [Entry, Bundle, Instructions]
        # @param target [String]
        # @return [Boolean] whether the row goes in item by item, into a real
        #   directory already there, rather than as a whole
        def merge?(entry, target)
          entry.directory? && File.directory?(target) && !File.symlink?(target) && !force
        end

        # Missing generated output means the build installs none, which is
        # worth a warning; anything else missing is merely not shipped.
        #
        # @param entry [Entry, Bundle, Instructions]
        # @return [Summary]
        def absent(entry)
          if entry.generated?
            reporter.warn("#{entry.label} #{dim("not built: nothing configured installs one")}")
          else
            reporter.note("#{entry.label} #{dim("not in the gem's resources")}")
          end
          Summary.zero.with(skipped: 1)
        end

        # Copies each item the installed folder lacks. Only what is new is
        # named; the rest is one number.
        #
        # @param entry [Entry, Bundle, Instructions]
        # @param target [String]
        # @return [Summary]
        def new_items(entry, target)
          fresh, there = entry.items.partition do |item|
            path = File.join(target, File.basename(item))
            !File.exist?(path) && !File.symlink?(path)
          end
          fresh.each { install_item(entry, item: it, target:) }
          report_items(entry.label, fresh.size, there.size)
          Summary.zero.with(copied: fresh.size, existing: there.size)
        end

        # @param entry [Entry, Bundle, Instructions]
        # @param item [String]
        # @param target [String]
        # @return [void]
        def install_item(entry, item:, target:)
          name = File.basename(item)
          copy_item(entry, item, File.join(target, name)) unless dry_run
          reporter.ok("#{entry.label}/#{name} #{dim("new")}")
        end

        # @param label [String]
        # @param fresh [Integer]
        # @param there [Integer]
        # @return [void]
        def report_items(label, fresh, there)
          detail = fresh.zero? ? "nothing new, #{there} already there" : "#{fresh} new, skipped #{there} already there"
          reporter.note("#{label} #{dim(detail)}")
        end

        # @param entry [Entry, Bundle, Instructions]
        # @return [Summary]
        def conflict(entry)
          reporter.warn("#{entry.label} already there, pass --overwrite to replace it")
          Summary.zero.with(conflicts: 1)
        end

        # @param entry [Entry, Bundle, Instructions]
        # @param target [String]
        # @return [Summary]
        def replace(entry, target)
          report_overrides(entry)
          save_edits(entry, target)
          unless dry_run
            FileUtils.rm_rf(target)
            entry.directory? ? copy_items(entry, target) : write_file(entry, target)
          end
          reporter.ok("#{entry.label} #{dim("<- #{entry.origin}")}")
          Summary.zero.with(copied: 1)
        end

        # A single installed file that differs from the one shipped holds
        # somebody's edits, and --overwrite asks for the shipped text, not for
        # those edits to vanish: they are moved aside under a {BackupName}.
        #
        # @param entry [Entry, Bundle, Instructions]
        # @param target [String]
        # @return [void]
        def save_edits(entry, target)
          return if entry.directory? || File.symlink?(target) || !File.file?(target)
          return if File.read(target) == entry.text

          saved = BackupName.free(target)
          FileUtils.mv(target, saved) unless dry_run
          reporter.warn("#{entry.label} held edits, saved as #{File.basename(saved)}")
        end

        # The profile replacing a generic section is what it is for, but a
        # replacement nobody hears about reads as the generic rule vanishing.
        #
        # @param entry [Entry, Bundle, Instructions]
        # @return [void]
        def report_overrides(entry)
          return if entry.directory?

          entry.overrides.each { reporter.warn("#{entry.label}: the profile's \"#{it}\" section replaces the generic one") }
        end

        # @param entry [Instructions]
        # @param target [String]
        # @return [void]
        def write_file(entry, target)
          File.write(target, entry.text)
          provenance.record(entry.label, target)
        end

        # @param entry [Entry, Bundle, Instructions]
        # @param target [String]
        # @return [void]
        def copy_items(entry, target)
          FileUtils.mkdir_p(target)
          provenance.clear(entry.label) if entry.generated?
          entry.items.each { copy_item(entry, it, File.join(target, File.basename(it))) }
        end

        # A generated row's items are recorded as they land, so a later run
        # can tell its own unedited copy from anything else.
        #
        # @param entry [Entry, Bundle, Instructions]
        # @param item [String]
        # @param dest [String]
        # @return [void]
        def copy_item(entry, item, dest)
          Tree.copy(item, dest)
          provenance.record(entry.label, dest) if entry.generated?
        end

        # @param text [String]
        # @return [String]
        def dim(text) = reporter.paint(text, 2)
      end
    end
  end
end
