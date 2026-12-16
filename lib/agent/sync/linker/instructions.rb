# frozen_string_literal: true

module Agent
  module Sync
    class Linker
      # Points every agent's global instructions file at ~/.agents/AGENTS.md:
      #
      #   ~/AGENTS.md                    the agents.md convention
      #   ~/.claude/CLAUDE.md            Claude Code
      #   $CODEX_HOME/AGENTS.md          Codex, ~/.codex by default
      #   ~/.config/AGENTS.md            Amp, which ignores XDG_CONFIG_HOME
      #   $XDG_CONFIG_HOME/opencode/...  opencode, ~/.config by default
      #   $XDG_CONFIG_HOME/agents/...    the agents.md global-path proposal
      #   ~/.agents/config/AGENTS.md     where installs before 3.1 put the file
      #
      # Each link but the last moves a real file aside first, dated, because a
      # real file there is exactly what stops the instructions reaching an
      # agent. The last one does so only under --overwrite: a real file there
      # is an old install the copy step could not carry over, because it
      # differs from ~/.agents/AGENTS.md, and it stays a conflict until a
      # human asks for it to be saved aside.
      class Instructions
        # @param context [Context]
        def initialize(context)
          @context = context
        end

        # @return [void]
        def call
          reporter.say(reporter.paint("Instructions", 1))
          targets.each { link.call(source: paths.agents_md, dest: it, label: label(it), backup: true) }
          link.call(source: paths.agents_md, dest: paths.legacy_agents_md, label: label(paths.legacy_agents_md),
                    backup: context.force)
          reporter.say
        end

        # @return [Array<String>] every link that moves a real file aside, in the order made
        def targets
          [File.join(paths.home, "AGENTS.md"),
           File.join(paths.claude, "CLAUDE.md"),
           File.join(paths.codex, "AGENTS.md"),
           File.join(paths.home, ".config", "AGENTS.md"),
           File.join(paths.config_home, "opencode", "AGENTS.md"),
           File.join(paths.config_home, "agents", "AGENTS.md")]
        end

        private

        # @return [Context]
        attr_reader :context

        # @return [Paths]
        def paths = context.paths

        # @return [Reporter]
        def reporter = context.reporter

        # @return [Link]
        def link = Link.new(context)

        # @param path [String]
        # @return [String] the path with the home directory shown as ~
        def label(path) = path.start_with?("#{paths.home}/") ? "~/#{path.delete_prefix("#{paths.home}/")}" : path
      end
    end
  end
end
