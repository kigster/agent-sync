# frozen_string_literal: true

require "fileutils"

module Agent
  module Sync
    class Linker
      # One linking run, step by step: the gems, the source check, the
      # instruction links, the shared folders, and the closing tally. The
      # selection decides which steps run: --agents-md alone makes only the
      # instruction links and installs no gems.
      class Run
        # @param context [Context]
        # @param runner [#system, nil] passed to {RequiredGems}; nil installs no gems
        def initialize(context, runner:)
          @context = context
          @runner = runner
        end

        # @return [Summary]
        # @raise [MissingSourceError]
        def call
          RequiredGems.new(context, runner:).call if runner && environment?
          header
          present = source_present?
          FileUtils.mkdir_p(paths.claude) unless context.dry_run
          Instructions.new(context).call if instructions?
          SharedFolders.new(context).call if present && environment?
          footer(context.tally.summary)
        end

        private

        # @return [Context]
        attr_reader :context
        # @return [#system, nil]
        attr_reader :runner

        # @return [Paths]
        def paths = context.paths

        # @return [Reporter]
        def reporter = context.reporter

        # @return [Boolean] whether this run makes the instruction links
        def instructions? = context.selection.include?(:agents_md)

        # @return [Boolean] whether this run links the shared folders and installs the gems
        def environment? = context.selection.environment?

        # @return [void]
        def header
          reporter.say
          reporter.say(reporter.paint("Linking #{paths.agents} into #{paths.claude}", 1))
          reporter.say(reporter.paint("dry run, nothing will be written", 33)) if context.dry_run
          reporter.say
        end

        # Missing is fatal for a real run and expected for a previewed one: under
        # dry run the copy has not created ~/.agents yet, and refusing to preview
        # this step because the one before was only previewed helps nobody. The
        # instruction links are previewed either way; the shared folders need
        # ~/.agents to list.
        #
        # @return [Boolean] whether ~/.agents is there to link from
        # @raise [MissingSourceError]
        def source_present?
          unless File.directory?(paths.agents)
            raise MissingSourceError, "#{paths.agents} does not exist; the install copy puts it there" unless context.dry_run

            reporter.note("#{paths.agents} does not exist yet; the install copy creates it")
            return false
          end
          check_agents_md! if instructions?
          true
        end

        # @return [void]
        # @raise [MissingSourceError] on a real run without ~/.agents/AGENTS.md
        def check_agents_md!
          return if File.file?(paths.agents_md)
          return reporter.note("#{paths.agents_md} is not there yet; the install copy puts it there") if context.dry_run

          missing_agents_md!
        end

        # An install from before 3.1 has the file at config/AGENTS.md, and only
        # the copy step moves it, so the message says which command does that.
        #
        # @return [void]
        # @raise [MissingSourceError]
        def missing_agents_md!
          message = "no AGENTS.md in #{paths.agents}"
          if File.file?(paths.legacy_agents_md) && !File.symlink?(paths.legacy_agents_md)
            message += "; #{paths.legacy_agents_md} is from an older install, " \
                       "run `agent-sync install --agents-md` to move it"
          end
          raise MissingSourceError, message
        end

        # @param summary [Summary]
        # @return [Summary] the same summary, for call to return
        def footer(summary)
          reporter.say
          reporter.say("  #{reporter.paint(summary.to_s, 1)}")
          if summary.conflicts?
            reporter.say
            reporter.say("  #{reporter.paint("Some targets were left alone. Nothing real is ever overwritten;", 33)}")
            reporter.say("  #{reporter.paint("move them aside yourself, or re-run with --overwrite for wrong symlinks.", 33)}")
          end
          reporter.say
          summary
        end
      end
    end
  end
end
