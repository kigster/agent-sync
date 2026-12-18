# frozen_string_literal: true

require_relative "sandbox"

# Finding the profile, and refusing everything that is not one, before any
# installer runs or anything is written.
RSpec.describe Agent::Sync::Sources::ConfigurationFile do
  subject(:file) { described_class.new(paths:, reporter:, runner:) }

  include_context "with a sources sandbox"

  # @return [String, nil] what load refused with, or nil when it did not
  def refusal
    file.load
    nil
  rescue Agent::Sync::ConfigError => e
    e.message
  end

  # @return [Array<String>] every path under the sandbox, to prove nothing was written
  def tree = Dir.glob("**/*", File::FNM_DOTMATCH, base: tmp).reject { it.end_with?("output.log") }.sort

  describe "a valid profile" do
    let(:config) { { "sources" => [] } }

    its(:path) { is_expected.to eq(File.join(home, ".config", "agent-sync", "profile", "config", "configuration.yml")) }
    its(:load) { is_expected.to be_a(Agent::Sync::Sources::Configuration) }
    its(:modified?) { is_expected.to be(false) }

    describe "with a legacy configuration as well" do
      before { write_yaml(paths.legacy_configs.first, "sorces" => []) }

      it("reads the profile and ignores the legacy file") { expect(file.load.sources).to eq([]) }
    end

    describe "under $XDG_CONFIG_HOME" do
      let(:paths) do
        super().with(config_home: File.join(tmp, "xdg"), profile: File.join(tmp, "xdg", "agent-sync", "profile"))
      end

      its(:label) { is_expected.to eq("#{tmp}/xdg/agent-sync/profile/config/configuration.yml") }
      its(:load) { is_expected.to be_a(Agent::Sync::Sources::Configuration) }
    end

    describe "reached through a symlink" do
      let(:config) { nil }
      let(:real) { File.join(home, ".config", "agent-sync", "profile") }
      let(:paths) { super().with(profile: File.join(tmp, "linked-profile")) }

      before do
        write_yaml(File.join(real, ".nsync.yml"), described_class::MARKER)
        write_yaml(File.join(real, "config", "configuration.yml"), "sources" => [])
        File.symlink(real, paths.profile)
      end

      its(:load) { is_expected.to be_a(Agent::Sync::Sources::Configuration) }
    end

    describe "whose configuration is a symlink" do
      before do
        File.rename(local_config, File.join(tmp, "elsewhere.yml"))
        File.symlink(File.join(tmp, "elsewhere.yml"), local_config)
      end

      it { expect(refusal).to include('configuration.yml is a symbolic link') }
    end

    describe "whose context links outside it" do
      before do
        FileUtils.mkdir_p(File.join(paths.profile, "context"))
        File.symlink("/etc", File.join(paths.profile, "context", "escape"))
      end

      it { expect(refusal).to include('links to /etc, outside') }
    end

    describe "whose configuration is not YAML" do
      before { File.write(local_config, "sources: [\n") }

      it { expect(refusal).to start_with("~/.config/agent-sync/profile/config/configuration.yml: ") }
    end
  end

  describe "a profile under git" do
    let(:config) { { "sources" => [] } }

    before { commit(paths.profile) }

    its(:modified?) { is_expected.to be(false) }

    describe "with an uncommitted edit to its configuration" do
      before { write_yaml(local_config, "sources" => [], "agents" => []) }

      its(:modified?) { is_expected.to be(true) }
      its(:load) { is_expected.to be_a(Agent::Sync::Sources::Configuration) }
    end

    describe "with an uncommitted edit elsewhere" do
      before { File.write(File.join(paths.profile, "README.md"), "mine\n") }

      its(:modified?) { is_expected.to be(false) }
    end
  end

  describe "a directory without the marker" do
    let(:config) { { "sources" => [] } }

    before { File.delete(paths.marker) }

    it { expect(refusal).to include('is not an agent-sync profile') }
  end

  describe "a marker that says something else" do
    let(:config) { { "sources" => [] } }

    before { write_yaml(paths.marker, "schema_version" => 2, "type" => "personal-profile") }

    it { expect(refusal).to include('is not an agent-sync profile') }
  end

  describe "a marker that is not YAML" do
    let(:config) { { "sources" => [] } }

    before { File.write(paths.marker, "[\n") }

    it { expect(refusal).to include('.nsync.yml is not YAML') }
  end

  describe "a profile with no configuration in it" do
    let(:config) { { "sources" => [] } }

    before { File.delete(local_config) }

    it { expect(refusal).to match(%r{no configuration at .*needs config/configuration\.yml}) }
  end

  describe "no profile and nothing else" do
    it { expect(refusal).to eq("no profile at ~/.config/agent-sync/profile; run `agent-sync generate` to create one") }

    it "writes nothing" do
      expect { refusal }.not_to(change { tree })
    end
  end

  [%w[~/.local/config/openlanes-configuration.yml 0], %w[~/.openlanes-configuration.yml 1],
   %w[~/.local/share/agent-sync/configuration.yml 2]].each do |label, index|
    describe "only a legacy configuration at #{label}" do
      let(:legacy) { paths.legacy_configs.fetch(index.to_i) }

      before { write_yaml(legacy, "sources" => []) }

      it { expect(refusal).to include("only a configuration from an older version at #{label}") }
      it { expect(refusal).to include("1. agent-sync generate --flow minimal", "agent-sync config validate") }
      it { expect(refusal).to include("#{label} is left as it is") }

      it "leaves it, and everything else, as it was" do
        expect { refusal }.not_to(change { [tree, File.read(legacy)] })
      end
    end
  end
end
