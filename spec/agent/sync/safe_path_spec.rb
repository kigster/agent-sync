# frozen_string_literal: true

require "fileutils"
require "tmpdir"

# SafePath.tree! decides what a copy may read, and a copy follows every link,
# so the check resolves links the same way: by where they really lead.
RSpec.describe Agent::Sync::SafePath do
  let(:tmp) { File.realpath(Dir.mktmpdir("safe-path")) }
  let(:root) { File.join(tmp, "root") }

  before do
    FileUtils.mkdir_p(File.join(root, "x", "y", "z", "w"))
    FileUtils.mkdir_p(File.join(root, "t"))
    FileUtils.mkdir_p(File.join(tmp, "outside", "secret"))
    File.write(File.join(tmp, "outside", "secret", "id"), "private\n")
  end

  after { FileUtils.rm_rf(tmp) }

  # @param path [String] relative to root
  # @param target [String]
  # @return [void]
  def link(path, target) = File.symlink(target, File.join(root, path))

  # @return [Exception, nil] what tree! raised
  def check
    described_class.tree!(root)
    nil
  rescue Agent::Sync::ConfigError => e
    e
  end

  describe ".tree!" do
    it("accepts a tree with no links") { expect(check).to be_nil }

    describe "with a link that stays inside" do
      before { link("x/y/to-t", "../../t") }

      it { expect(check).to be_nil }
    end

    # Lexically root/x/outside/secret; through the first link, ../../outside/secret.
    describe "with a chain of links whose .. climbs from where an earlier link leads" do
      before do
        link("x/y/z/w/s", "../../../../t")
        link("x/y/z/w/L", "s/../../../../outside/secret")
      end

      it { expect(check).to be_a(Agent::Sync::ConfigError).and have_attributes(message: %r{x/y/z/w/L links to .*outside}) }
    end

    describe "with a link to a sibling whose name starts with the root's" do
      before do
        FileUtils.mkdir_p("#{root}-evil")
        link("x/sibling", "../../root-evil")
      end

      it { expect(check).to be_a(Agent::Sync::ConfigError).and have_attributes(message: /outside/) }
    end

    describe "with a link that leads nowhere" do
      before { link("x/gone", "missing") }

      it { expect(check).to be_a(Agent::Sync::ConfigError).and have_attributes(message: %r{x/gone .*leads nowhere}) }
    end

    describe "with two folders that link to each other" do
      before do
        FileUtils.mkdir_p(File.join(root, "a"))
        FileUtils.mkdir_p(File.join(root, "b"))
        link("a/to-b", "../b")
        link("b/to-a", "../a")
      end

      it { expect(check).to be_a(Agent::Sync::ConfigError).and have_attributes(message: /a folder that holds it/) }
    end

    describe "with a link to itself" do
      before { link("x/self", "self") }

      it { expect(check).to be_a(Agent::Sync::ConfigError).and have_attributes(message: /loops/) }
    end
  end
end
