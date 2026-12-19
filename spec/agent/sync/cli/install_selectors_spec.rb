# frozen_string_literal: true

# --[no-]skills, --[no-]plugins and --[no-]agents-md: none installs
# everything, --x only those parts, --no-x everything but those.
RSpec.describe Agent::Sync::CLI::Install, type: :aruba do
  include_context "with an install home"

  # @param rel [String] a path below the temp home
  # @return [String]
  def at(rel) = File.join(home, rel)

  describe "when run with --agents-md alone" do
    let(:flags) { "--agents-md" }

    it { is_expected.to have_exit_status(0) }
    it { expect(File.read(at(".agents/AGENTS.md"))).to start_with("#") }
    it { expect(%w[AGENTS.md .claude/CLAUDE.md .codex/AGENTS.md .config/agents/AGENTS.md].map { File.symlink?(at(it)) }).to all(be(true)) }
    it { expect(Dir.children(agents).reject { it.start_with?(".") }).to contain_exactly("AGENTS.md", "config") }
    it { expect(File).not_to exist(at(".claude/skills")) }
    it { expect(File).not_to exist(File.join(work, "configuration.yml")) }
    it { expect(Kernel).not_to have_received(:system) }
    it { is_expected.not_to have_output(/Assembling/) }
  end

  describe "when run with --agents-md --skills" do
    let(:flags) { "--agents-md --skills --no-sources" }

    it { is_expected.to have_exit_status(0) }
    it { expect(Dir.children(agents).reject { it.start_with?(".") }).to contain_exactly("AGENTS.md", "config", "skills") }
    it { expect(File).to be_symlink(at("AGENTS.md")) }
    it { expect(File).to be_symlink(at(".claude/skills")) }
  end

  describe "when run with --skills" do
    let(:flags) { "--skills --no-sources" }

    it { expect(Dir.children(agents).reject { it.start_with?(".") }).to contain_exactly("skills") }
    it { expect(File).not_to exist(at("AGENTS.md")) }
  end

  describe "when run with --plugins" do
    let(:flags) { "--plugins --no-sources" }

    it { is_expected.to have_exit_status(0) }
    it { expect(Dir.children(agents).reject { it.start_with?(".") }).to contain_exactly("plugins") }
  end

  describe "when run with --no-skills" do
    let(:flags) { "--no-skills --no-sources" }

    it { is_expected.to have_exit_status(0) }
    it { expect(Dir.children(agents).reject { it.start_with?(".") }).to contain_exactly("AGENTS.md", "bin", "config", "context", "plugins") }
  end

  describe "when run with --no-plugins" do
    let(:flags) { "--no-plugins --no-sources" }

    it { expect(Dir.children(agents).reject { it.start_with?(".") }).to contain_exactly("AGENTS.md", "bin", "config", "context", "skills") }
  end

  describe "when run with --no-agents-md" do
    let(:flags) { "--no-agents-md --no-sources" }

    it { is_expected.to have_exit_status(0) }
    it { expect(Dir.children(agents).reject { it.start_with?(".") }).to contain_exactly("bin", "context", "plugins", "skills") }
    it { expect(File).not_to exist(at("AGENTS.md")) }
    it { expect(File).to be_symlink(at(".claude/skills")) }
  end

  describe "when run with --no-skills --no-plugins" do
    let(:flags) { "--no-skills --no-plugins --no-sources" }

    it { expect(Dir.children(agents).reject { it.start_with?(".") }).to contain_exactly("AGENTS.md", "bin", "config", "context") }
  end

  describe "when --skills and --no-plugins are mixed" do
    let(:flags) { "--skills --no-plugins --no-sources" }

    it { is_expected.to have_exit_status(2) }
    it { is_expected.to have_output(/--skills selects parts and --no-plugins leaves parts out/) }
    it { expect(File).not_to exist(agents) }
  end

  {
    "--agents-md" => [%r{~/.config/agents/AGENTS.md -> ../../.agents/AGENTS.md}, /would install gems|Assembling/],
    "--skills --no-sources" => [/selection: only --skills/, %r{~/AGENTS.md ->}],
    "--plugins --no-sources" => [/selection: only --plugins/, %r{~/AGENTS.md ->}],
    "--no-skills --no-sources" => [/selection: everything except --skills/, /skills <-/],
    "--no-plugins --no-sources" => [/selection: everything except --plugins/, /plugins <-/],
    "--no-agents-md --no-sources" => [/selection: everything except --agents-md/, /AGENTS.md ->/]
  }.each do |selectors, (shown, hidden)|
    describe "when run with #{selectors} --dry-run" do
      let(:flags) { "#{selectors} --dry-run" }

      it { is_expected.to have_exit_status(0) }
      it { is_expected.to have_output(shown) }
      it { is_expected.not_to have_output(hidden) }
      it { expect(File).not_to exist(agents) }
    end
  end

  describe "when an old install kept AGENTS.md in ~/.agents/config and runs --agents-md --dry-run" do
    let(:flags) { "--agents-md --dry-run" }
    let(:existing) { { ".agents/config/AGENTS.md" => "edited by hand\n" } }

    it { is_expected.to have_exit_status(0) }
    it { is_expected.to have_output(%r{config/AGENTS.md moved to AGENTS.md}) }
    it { expect(File.read(at(".agents/config/AGENTS.md"))).to eq("edited by hand\n") }
  end

  # The layout an install before 3.1 left: the instructions as a real file in
  # ~/.agents/config, and the agents linked to it. The carry-over moves or
  # removes that file before the link step runs, so those links dangle and
  # are repointed without --overwrite. A dry run moves nothing, and still has
  # to preview the run that would.
  {
    "holds edits" => "edited by hand\n",
    "is the one the gem ships" => File.read(File.expand_path("../../../../resources/config/AGENTS.md", __dir__))
  }.each do |what, body|
    ["--agents-md", "--agents-md --dry-run"].each do |selectors|
      describe "when the old ~/.agents/config/AGENTS.md #{what}, is linked from three agents and runs #{selectors}" do
        let(:flags) { selectors }
        let(:existing) { { ".agents/config/AGENTS.md" => body } }
        let(:existing_links) do
          { "AGENTS.md" => ".agents/config/AGENTS.md", ".claude/CLAUDE.md" => "../.agents/config/AGENTS.md",
            ".codex/AGENTS.md" => "../.agents/config/AGENTS.md" }
        end

        # The real run repoints the link; a dry run leaves it as it was.
        let(:claude_md_target) { selectors.end_with?("--dry-run") ? "../.agents/config/AGENTS.md" : "../.agents/AGENTS.md" }

        it { is_expected.to have_exit_status(0) }
        it { is_expected.to have_output(/linked 7   already 0   skipped 0   pruned 0   conflicts 0/) }
        it { is_expected.not_to have_output(/pass --overwrite to repoint it|exists and is not a symlink/) }
        it { expect(File.readlink(at(".claude/CLAUDE.md"))).to eq(claude_md_target) }
      end
    end
  end

  # Links a person made, which still lead to a file once the carry-over has
  # run, so they are somebody's decision: a conflict in both runs, never
  # repointed.
  ["--agents-md", "--agents-md --dry-run"].each do |selectors|
    # ~/.agents/AGENTS.md links to the old file, and ~/AGENTS.md reaches it
    # through a dotfiles link. The carry-over moves the old file into
    # ~/.agents/AGENTS.md, so the chain still ends at a file.
    describe "when ~/AGENTS.md reaches the old file through a dotfiles link and runs #{selectors}" do
      let(:flags) { selectors }
      let(:existing) { { ".agents/config/AGENTS.md" => "edited by hand\n" } }
      let(:existing_links) do
        { "AGENTS.md" => "dotfiles/AGENTS.md", "dotfiles/AGENTS.md" => "../.agents/AGENTS.md",
          ".agents/AGENTS.md" => "config/AGENTS.md" }
      end

      it { is_expected.to have_exit_status(0) }
      it { is_expected.to have_output(/linked 6   already 0   skipped 0   pruned 0   conflicts 1/) }
      it { is_expected.to have_output(%r{~/AGENTS.md points at dotfiles/AGENTS.md, pass --overwrite to repoint it}) }
      it { expect(File.readlink(at("AGENTS.md"))).to eq("dotfiles/AGENTS.md") }
    end

    # ~/.claude is a linked dotfiles directory, and CLAUDE.md in it links to
    # a file one level up from where it really sits, not from ~/.claude.
    describe "when ~/.claude is a linked directory whose CLAUDE.md links to a file beside it and runs #{selectors}" do
      let(:flags) { selectors }
      let(:existing) { { ".agents/config/AGENTS.md" => "edited by hand\n", "dotfiles/mine.md" => "my own\n" } }
      let(:existing_links) { { ".claude" => "dotfiles/claude", "dotfiles/claude/CLAUDE.md" => "../mine.md" } }

      it { is_expected.to have_exit_status(0) }
      it { is_expected.to have_output(/linked 6   already 0   skipped 0   pruned 0   conflicts 1/) }
      it { is_expected.to have_output(%r{~/.claude/CLAUDE.md points at ../mine.md, pass --overwrite to repoint it}) }
      it { expect(File.readlink(at("dotfiles/claude/CLAUDE.md"))).to eq("../mine.md") }
    end
  end

  describe "--help" do
    let(:flags) { "--help" }

    it { is_expected.to have_output(/--\[no-\]agents-md/) }
    it { is_expected.to have_output(/--\[no-\]skills/) }
  end
end
