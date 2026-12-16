# frozen_string_literal: true

module Agent
  module Sync
    module CLI
      # Builds this machine's agentic environment in three steps: assemble
      # skills and plugins from the configuration, copy them into ~/.agents
      # with every link resolved, then link ~/.agents into ~/.claude and every
      # agent's instructions file to ~/.agents/AGENTS.md.
      #
      # `--[no-]skills`, `--[no-]plugins` and `--[no-]agents-md` narrow the run
      # through a {Selection}, and each step runs only when the selection needs
      # it: `--agents-md` alone fetches no source and installs no gem.
      class Install < Command
        desc "Install everything the configuration lists into ~/.agents, then link it into ~/.claude"

        option :dry_run, type: :boolean, default: false, aliases: ["-n"], desc: "Say what would happen, change nothing"
        option :overwrite, type: :boolean, default: false,
                           desc: "Replace what is already in ~/.agents and repoint links that aim elsewhere"
        option :refetch, type: :boolean, default: false, desc: "Wipe the cloned sources and clone every one again"
        option :sources, type: :boolean, default: true, desc: "Assemble skills and plugins first (--no-sources copies what is there)"
        option :setup, type: :boolean, default: true, desc: "Link ~/.agents into ~/.claude afterwards"
        option :gems, type: :boolean, default: true, desc: "Install the openlanes and agent-lock gems while linking"
        option :executables, type: :boolean, default: true,
                             desc: "Run agent, executable and command installers (claude, npx, curl)"
        # No default on the three selectors: absent (nil) means "no say", which
        # is not the same as --no-x (false).
        option :skills, type: :boolean,
                        desc: "Install skills; alone or with --plugins/--agents-md, only those. --no-skills: all but skills"
        option :plugins, type: :boolean,
                         desc: "Install plugins; alone or with --skills/--agents-md, only those. --no-plugins: all but plugins"
        option :agents_md, type: :boolean,
                           desc: "Install ~/.agents/AGENTS.md and link every agent to it; alone, nothing else. " \
                                 "--no-agents-md: all but that"

        example ["", "--dry-run", "--agents-md", "--skills --plugins", "--no-skills", "--skills --no-executables",
                 "--overwrite"]

        # @param options [Hash{Symbol => Boolean, nil}] the flags above
        # @return [void]
        # @raise [Selection::Conflict] when --x and --no-y are mixed
        def call(**options)
          selection = Selection.from_flags(options)
          dry_run = options[:dry_run]
          return if assemble?(options, selection) && assemble(dry_run:, refetch: options[:refetch],
                                                              executables: options[:executables]) == :seeded

          copier = Copier.new(paths:, reporter:, dry_run:, force: options[:overwrite], selection:)
          copier.call
          link(dry_run:, overwrite: options[:overwrite], gems: options[:gems], selection:, vacated: copier.vacated) if options[:setup]
          Copier::PathHint.new(paths:, reporter:).call if selection.include?(Selection::CORE)
        end

        private

        # @param dry_run [Boolean]
        # @param overwrite [Boolean] repoint links that aim somewhere else
        # @param gems [Boolean] install the gems agents rely on
        # @param selection [Selection]
        # @param vacated [Array<String>] what the copy moved out of the way, see {Copier#vacated}
        # @return [void]
        def link(dry_run:, overwrite:, gems:, selection:, vacated:)
          Linker.new(paths:, reporter:, dry_run:, force: overwrite, runner: (Kernel if gems), selection:, vacated:).call
        end

        # @param options [Hash{Symbol => Boolean, nil}]
        # @param selection [Selection]
        # @return [Boolean] whether to fetch sources: only skills, plugins and
        #   the executables come from there, so AGENTS.md alone does not
        def assemble?(options, selection) = options[:sources] && selection.environment?

        # @param dry_run [Boolean]
        # @param refetch [Boolean]
        # @param executables [Boolean]
        # @return [Symbol] :installed, or :seeded when a first run only wrote a configuration to edit
        def assemble(dry_run:, refetch:, executables:)
          reporter.say(reporter.paint("Assembling skills and plugins", 1))
          Sources.new(paths:, reporter:).install(dry_run:, force: refetch, executables:)
        end
      end
    end
  end
end
