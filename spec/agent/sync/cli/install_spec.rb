# frozen_string_literal: true

RSpec.describe Agent::Sync::CLI::Install, type: :aruba do
  include_context "with an install home"

  it { is_expected.to have_exit_status(0) }
  it { expect(File).to exist(File.join(agents, "skills", "tidy", "SKILL.md")) }
  it { expect(File).to be_executable(File.join(agents, "bin", "pr-review-labels")) }
  it { expect(File).to be_symlink(File.join(claude, "CLAUDE.md")) }
  it { expect(File).to be_symlink(File.join(home, "AGENTS.md")) }
  it { expect(File).to be_file(File.join(agents, "AGENTS.md")) }
  it { expect(File).to be_symlink(File.join(home, ".codex", "AGENTS.md")) }
  it { expect(File).to be_symlink(File.join(home, ".config", "opencode", "AGENTS.md")) }
  it { expect(File).to be_symlink(File.join(agents, "config", "AGENTS.md")) }

  describe "when run with --no-setup" do
    let(:flags) { "--no-sources --no-gems --no-setup" }

    it { expect(File).to exist(File.join(agents, "skills", "tidy", "SKILL.md")) }
    it { expect(File).not_to exist(File.join(claude, "CLAUDE.md")) }
  end

  describe "when run with --dry-run" do
    let(:flags) { "--no-sources --dry-run" }

    it { is_expected.to have_exit_status(0) }
    it { expect(File).not_to exist(agents) }
    it { is_expected.to have_output(/would install gems/) }
  end

  describe "when only skills are selected" do
    let(:flags) { "--no-sources --no-gems --no-setup --skills" }

    it { is_expected.to have_exit_status(0) }
    it { expect(Dir).to exist(File.join(agents, "skills")) }
    it { expect(File).not_to exist(File.join(agents, "context")) }
  end

  # An install before 3.1: the instructions are a real, edited file at
  # ~/.agents/config/AGENTS.md, and a dated backup from an earlier run sits
  # beside ~/AGENTS.md.
  describe "when upgrading an install that kept AGENTS.md in ~/.agents/config" do
    let(:backup) { File.join(home, "AGENTS.md.backup.on.2026-01-01") }
    let(:existing) { { ".agents/config/AGENTS.md" => "edited by hand\n", "AGENTS.md.backup.on.2026-01-01" => "an old backup\n" } }

    it { is_expected.to have_exit_status(0) }
    it { expect(File.read(File.join(agents, "AGENTS.md"))).to eq("edited by hand\n") }
    it { expect(File.readlink(File.join(agents, "config", "AGENTS.md"))).to eq("../../.agents/AGENTS.md") }
    it { expect(File.read(File.join(home, "AGENTS.md"))).to eq("edited by hand\n") }
    it { expect(File.read(backup)).to eq("an old backup\n") }
  end

  describe "when sources run and no configuration exists yet" do
    let(:flags) { "--no-gems" }

    it { is_expected.to have_exit_status(0) }
    it { expect(File).to exist(File.join(work, "configuration.yml")) }
    it { expect(File).not_to exist(agents) }
  end
end
