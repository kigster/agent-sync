# frozen_string_literal: true

module Agent
  module Sync
    # Every directory agent-sync reads from or writes to, resolved once and
    # passed down, so nothing below the CLI reads ENV or Dir.home itself.
    #
    # @example
    #   paths = Agent::Sync::Paths.default
    #   paths.skills_source #=> ".../gems/agent-sync-3.0.0/resources/skills"
    #   paths.work          #=> "/Users/you/.local/share/agent-sync"
    #
    # @!attribute [r] codex
    #   @return [String] Codex's home, $CODEX_HOME or ~/.codex
    # @!attribute [r] config_home
    #   @return [String] $XDG_CONFIG_HOME or ~/.config, where Amp, opencode
    #     and the agents.md proposal look for a global AGENTS.md
    Paths = Data.define(:resources, :work, :agents, :claude, :home, :codex, :config_home) do
      # @param env [Hash{String => String}] usually ENV
      # @param home [String] the user's home directory
      # @return [Paths] the defaults, each overridable through env
      def self.default(env: ENV, home: Dir.home)
        new(
          resources: env.fetch("AGENT_SYNC_RESOURCES") { File.expand_path("../../../resources", __dir__) },
          work: env.fetch("AGENT_SYNC_ROOT") { File.join(home, ".local", "share", "agent-sync") },
          agents: env.fetch("AGENTS_DIR") { File.join(home, ".agents") },
          claude: env.fetch("CLAUDE_DIR") { File.join(home, ".claude") },
          home:,
          codex: absolute(env["CODEX_HOME"]) || File.join(home, ".codex"),
          config_home: absolute(env["XDG_CONFIG_HOME"]) || File.join(home, ".config")
        )
      end

      # The XDG rule, applied to CODEX_HOME as well: an empty or relative value
      # counts as unset.
      #
      # @param value [String, nil]
      # @return [String, nil] value when it is an absolute path
      def self.absolute(value) = (value if value && File.absolute_path?(value))

      # @param resources [String]
      # @param work [String]
      # @param agents [String]
      # @param claude [String]
      # @param home [String]
      # @param codex [String] defaults to ~/.codex
      # @param config_home [String] defaults to ~/.config
      def initialize(resources:, work:, agents:, claude:, home:,
                     codex: File.join(home, ".codex"), config_home: File.join(home, ".config"))
        super
      end

      # @return [String] the instructions every agent reads, as installed
      def agents_md = File.join(agents, "AGENTS.md")

      # @return [String] where an install before 3.1 put them; now a link to {#agents_md}
      def legacy_agents_md = File.join(agents, "config", "AGENTS.md")

      # @return [String] the instructions as the gem ships them
      def agents_md_source = File.join(resources, "config", "AGENTS.md")

      # @return [String] the machine's configuration, which `config install` writes
      def home_config = File.join(home, ".local", "config", "openlanes-configuration.yml")

      # The files a configuration is read from, first one present wins.
      #
      # @return [Array<String>]
      def config_candidates
        [home_config, File.join(home, ".openlanes-configuration.yml"),
         File.join(work, "configuration.yml")]
      end

      # @return [String] the configuration in use, or where `config install` puts one
      def config_file = config_candidates.find { File.file?(it) } || home_config

      # @return [String] the template every configuration starts from
      def example_config = File.join(resources, "configuration.example.yml")

      # @return [String] the JSON schema `config validate` checks against
      def config_schema = File.join(resources, "configuration.schema.json")

      # @return [String] skills authored in this gem
      def skills_source = File.join(resources, "skills")

      # @return [String] where sources are cloned or run
      def staging = File.join(work, ".sources")

      # @return [String] the assembled skills, before the copy into ~/.agents
      def skills = File.join(work, "skills")

      # @return [String] the assembled plugin bundles
      def plugins = File.join(work, "plugins")
    end
  end
end
