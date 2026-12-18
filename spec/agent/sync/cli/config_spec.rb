# frozen_string_literal: true

require "fileutils"

RSpec.describe Agent::Sync::CLI::Config, type: :aruba do
  subject(:command) { last_command_started }

  let(:home) { expand_path("home") }
  let(:target) { File.join(home, ".config", "agent-sync", "profile", "config", "configuration.yml") }

  before do
    FileUtils.mkdir_p(home)
    set_environment_variable("HOME", home)
    set_environment_variable("XDG_CONFIG_HOME", File.join(home, ".config"))
    set_environment_variable("AGENT_SYNC_ROOT", expand_path("work"))
  end

  describe "install, which generate replaced" do
    before { run_command_and_stop("agent-sync config install", fail_on_error: false) }

    it { is_expected.not_to have_exit_status(0) }
    it { expect(File).not_to exist(target) }
  end

  describe "validate" do
    before { run_command_and_stop("agent-sync config validate #{file}", fail_on_error: false) }

    let(:file) { expand_path("candidate.yml") }

    describe "when the file matches the schema" do
      let(:file) { expand_path("candidate.yml").tap { File.write(it, "sources: []\n") } }

      it { is_expected.to have_exit_status(0) }
      it { is_expected.to have_output(/is valid/) }
    end

    describe "when the file breaks the schema" do
      let(:file) { expand_path("candidate.yml").tap { File.write(it, "sources:\n  - name: x\n    type: nonsense\n") } }

      it { is_expected.to have_exit_status(78) }
      it { is_expected.to have_output(%r{/sources/0/type}) }
    end

    describe "when the file is missing" do
      it { is_expected.to have_exit_status(78) }
      it { is_expected.to have_output(/no configuration at/) }
    end

    describe "when the file is not YAML" do
      let(:file) { expand_path("candidate.yml").tap { File.write(it, "sources: [\n") } }

      it { is_expected.to have_exit_status(78) }
      it { is_expected.to have_output(/not valid YAML/) }
    end

    describe "when it is the example the gem ships" do
      let(:file) { Agent::Sync::Paths.default(home:).example_config }

      it { is_expected.to have_exit_status(0) }
    end

    describe "when the schema accepts it and the installer does not" do
      let(:file) do
        expand_path("candidate.yml").tap { File.write(it, "sources:\n  - name: x\n    type: skills\n    repo: r\n    include_skills: /(/\n") }
      end

      it { is_expected.to have_exit_status(78) }
      it { is_expected.to have_output(/candidate\.yml: x: include_skills/) }
    end
  end

  describe "validate with no file" do
    before do
      install_profile(home, profile) if profile
      run_command_and_stop("agent-sync config validate", fail_on_error: false)
    end

    let(:profile) { "sources: []\n" }

    it { is_expected.to have_exit_status(0) }
    it { is_expected.to have_output(/profile.config.configuration\.yml is valid/) }

    describe "when there is no profile" do
      let(:profile) { nil }

      it { is_expected.to have_exit_status(78) }
      it { is_expected.to have_output(/no profile at .*agent-sync generate/) }
    end
  end

  describe "edit" do
    before do
      install_profile(home, existing) if existing
      set_environment_variable("EDITOR", editor)
      run_command_and_stop("agent-sync config edit", fail_on_error: false)
    end

    let(:existing) { nil }
    let(:editor) { "true" }

    describe "when there is no profile yet" do
      it { is_expected.to have_exit_status(78) }
      it { is_expected.to have_output(/generate/) }
    end

    describe "when the edit leaves a valid file" do
      let(:existing) { "agents: []\n" }
      let(:editor) { "sh -c 'echo \"sources: []\" > \"$0\"'" }

      it { is_expected.to have_exit_status(0) }
      it { is_expected.to have_output(/is valid/) }
    end

    describe "when the edit breaks the schema" do
      let(:existing) { "agents: []\n" }
      let(:editor) { "sh -c 'echo \"bogus: 1\" > \"$0\"'" }

      it { is_expected.to have_exit_status(78) }
    end

    describe "when the editor fails" do
      let(:existing) { "agents: []\n" }
      let(:editor) { "false" }

      it { is_expected.to have_exit_status(1) }
      it { is_expected.to have_output(/editor exited/) }
    end
  end
end
