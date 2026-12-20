# frozen_string_literal: true

require "open3"
require "tmpdir"

# `resources/bin/create-worktree` is a shell executable, so it is tested the way
# it is used: against throwaway git repositories, with a bare repository as
# `origin` and a real `git worktree add` behind every example.
RSpec.describe "resources/bin/create-worktree" do
  let(:script) { File.expand_path("../resources/bin/create-worktree", __dir__) }
  let(:root) { Dir.mktmpdir("create-worktree") }
  let(:origin) { File.join(root, "origin.git") }
  let(:main) { File.join(File.realpath(root), "main") }
  let(:worktree) { File.join(main, ".worktrees", "fix-login-bug") }
  let(:identity) { %w[-c user.email=alan.turing@manchester.edu -c user.name=Alan\ Turing -c commit.gpgsign=false] }

  after { FileUtils.remove_entry(root) if File.directory?(root) }

  def git(dir, *args)
    out, err, status = Open3.capture3("git", "-C", dir, *identity, *args)
    raise "git #{args.first} failed: #{err}" unless status.success?

    out
  end

  # A clone of a bare origin with one commit pushed to main, a tracked
  # .gitignore, and an ignored .env that only the primary checkout holds.
  def seed(gitignore: ".env\n", with_origin: true)
    FileUtils.mkdir_p(root)
    if with_origin
      git(root, "init", "-q", "--bare", "-b", "main", origin)
      git(root, "clone", "-q", origin, main)
    else
      FileUtils.mkdir_p(main)
      git(main, "init", "-q", "-b", "main")
    end
    File.write(File.join(main, ".gitignore"), gitignore) if gitignore
    File.write(File.join(main, "tracked.txt"), "tracked\n")
    git(main, "add", "-A")
    git(main, "commit", "-qm", "seed")
    git(main, "push", "-q", "origin", "main") if with_origin
    git(main, "remote", "set-head", "origin", "main") if with_origin
    File.write(File.join(main, ".env"), "SECRET=from-main\n")
  end

  # @return [Array(String, String, Process::Status)] STDOUT, STDERR, status
  def run(*, chdir: main)
    Open3.capture3({ "NO_COLOR" => "1", "USER" => "kig" }, script, *, chdir: chdir)
  end

  def push_from_another_clone
    other = File.join(root, "other")
    git(root, "clone", "-q", origin, other)
    File.write(File.join(other, "remote.txt"), "remote\n")
    git(other, "add", "-A")
    git(other, "commit", "-qm", "remote")
    git(other, "push", "-q", "origin", "main")
  end

  def gitignore = File.join(main, ".gitignore")
  def branches = git(main, "branch", "--list").split("\n").map { |line| line.delete("*+ ") }

  context "with an origin" do
    before { seed }

    describe "the happy path" do
      subject(:result) { run("fix", "login", "bug") }

      it "prints only the worktree path on STDOUT" do
        expect(result[0]).to eq("#{worktree}\n")
      end

      it "succeeds" do
        expect(result[2]).to be_success, result[1]
      end

      it "creates the worktree under .worktrees without the user prefix" do
        result
        expect(File).to exist(File.join(worktree, "tracked.txt"))
      end

      it "names the branch from the words through create-branch-name" do
        result
        expect(branches).to include("kig/fix-login-bug")
      end

      it "checks the new branch out in the worktree" do
        result
        expect(git(worktree, "rev-parse", "--abbrev-ref", "HEAD").strip).to eq("kig/fix-login-bug")
      end

      it "sets no upstream on the branch" do
        result
        _out, _err, status = Open3.capture3("git", "-C", main, "config", "--get", "branch.kig/fix-login-bug.remote")
        expect(status).not_to be_success
      end
    end

    describe "the base" do
      before do
        File.write(File.join(main, "later.txt"), "later\n")
        git(main, "add", "-A")
        git(main, "commit", "-qm", "local only")
        git(main, "branch", "release", "HEAD~1")
      end

      it "defaults to origin's default branch, not the local one" do
        run("fix", "login", "bug")
        expect(File).not_to exist(File.join(worktree, "later.txt"))
      end

      it "takes --base" do
        run("--base", "main", "fix", "login", "bug")
        expect(File).to exist(File.join(worktree, "later.txt"))
      end

      it "fails on a --base that does not exist" do
        _out, err, status = run("--base", "nope", "fix", "login", "bug")
        expect([status.success?, err]).to match([false, /base ref does not exist/])
      end

      it "picks up commits pushed to origin since the clone" do
        push_from_another_clone
        run("fix", "login", "bug")
        expect(File).to exist(File.join(worktree, "remote.txt"))
      end
    end

    describe "--branch" do
      it "uses the given name and still drops the prefix for the directory" do
        out, = run("--branch", "kig/login-repair")
        expect(out).to eq("#{File.join(main, ".worktrees", "login-repair")}\n")
      end

      it "creates that branch" do
        run("--branch", "kig/login-repair")
        expect(branches).to include("kig/login-repair")
      end

      it "turns extra slashes into dashes" do
        out, = run("--branch", "kig/feat/login")
        expect(out).to eq("#{File.join(main, ".worktrees", "feat-login")}\n")
      end
    end

    describe "branch names it cannot derive" do
      it "gives up on words that make a name over 50 characters instead of hanging" do
        _out, err, status = run(*%w[a very long description of the work that goes well past the limit of fifty])
        expect([status.success?, err]).to match([false, /could not derive a branch name/])
      end

      it "fails with a usage error and no words" do
        _out, _err, status = run
        expect(status.exitstatus).to eq(64)
      end

      it "fails with a usage error on an unknown option" do
        _out, _err, status = run("--bogus", "x")
        expect(status.exitstatus).to eq(64)
      end

      it "prints its header for --help" do
        out, _err, status = run("--help")
        expect([status.success?, out]).to match([true, /create-worktree: cut a new git worktree/])
      end
    end

    describe ".gitignore" do
      it "gains .worktrees/ once, with a comment" do
        run("fix", "login", "bug")
        expect(File.read(gitignore)).to eq(".env\n# Git worktrees made by create-worktree\n.worktrees/\n")
      end

      it "says the change must be committed" do
        _out, err, = run("fix", "login", "bug")
        expect(err).to include("commit that .gitignore change")
      end

      it "does not commit it" do
        run("fix", "login", "bug")
        expect(git(main, "status", "--porcelain")).to include(".gitignore")
      end

      it "is not duplicated by a second run" do
        run("fix", "login", "bug")
        run("fix", "other", "thing")
        expect(File.read(gitignore).scan(".worktrees/").size).to eq(1)
      end

      it "adds a newline first when the file lacks one" do
        File.write(gitignore, ".env")
        run("fix", "login", "bug")
        expect(File.read(gitignore)).to start_with(".env\n# Git worktrees")
      end
    end

    describe "a repository that already ignores .worktrees/" do
      before { File.write(gitignore, ".env\n.worktrees/\n") }

      it "leaves .gitignore byte-identical" do
        expect { run("fix", "login", "bug") }.not_to(change { File.binread(gitignore) })
      end

      it "does not mention a .gitignore change" do
        _out, err, = run("fix", "login", "bug")
        expect(err).not_to include("commit that .gitignore change")
      end
    end

    describe "a repository without a .gitignore" do
      before do
        git(main, "rm", "-q", ".gitignore")
        git(main, "commit", "-qm", "drop gitignore")
        File.write(File.join(main, ".env"), "SECRET=from-main\n")
      end

      it "creates one holding .worktrees/" do
        run("fix", "login", "bug")
        expect(File.read(gitignore)).to eq("# Git worktrees made by create-worktree\n.worktrees/\n")
      end
    end

    describe "--dry-run" do
      subject(:result) { run("-n", "fix", "login", "bug") }

      it "prints nothing on STDOUT" do
        expect(result[0]).to eq("")
      end

      it "reports the branch, path, base and gitignore change on STDERR" do
        expect(result[1]).to include("kig/fix-login-bug", worktree, "origin/main", "would add .worktrees/")
      end

      it "creates no worktree" do
        result
        expect(File).not_to exist(worktree)
      end

      it "creates no branch" do
        result
        expect(branches).not_to include("kig/fix-login-bug")
      end

      it "leaves .gitignore untouched" do
        expect { result }.not_to(change { File.binread(gitignore) })
      end
    end

    describe "refusals" do
      it "refuses when the branch exists, changing nothing" do
        git(main, "branch", "kig/fix-login-bug")
        expect { run("fix", "login", "bug") }.not_to(change { File.binread(gitignore) })
      end

      it "reports the existing branch" do
        git(main, "branch", "kig/fix-login-bug")
        _out, err, status = run("fix", "login", "bug")
        expect([status.exitstatus, err]).to match([1, /branch already exists/])
      end

      it "refuses when the path exists" do
        FileUtils.mkdir_p(worktree)
        _out, err, status = run("fix", "login", "bug")
        expect([status.exitstatus, err]).to match([1, /path already exists/])
      end

      it "creates no branch when the path exists" do
        FileUtils.mkdir_p(worktree)
        run("fix", "login", "bug")
        expect(branches).not_to include("kig/fix-login-bug")
      end

      it "refuses outside a git repository" do
        plain = File.join(root, "plain")
        FileUtils.mkdir_p(plain)
        _out, err, status = run("fix", "login", "bug", chdir: plain)
        expect([status.exitstatus, err]).to match([1, /not inside a git repository/])
      end
    end

    describe "running from inside another worktree" do
      let(:sibling) { File.join(root, "sibling") }

      before { git(main, "worktree", "add", "-q", sibling, "-b", "sibling") }

      it "still places the new worktree under the primary checkout" do
        out, = run("fix", "login", "bug", chdir: sibling)
        expect(out).to eq("#{worktree}\n")
      end
    end

    describe "seeding" do
      it "copies an ignored .env through setup-worktree" do
        run("fix", "login", "bug")
        expect(File.read(File.join(worktree, ".env"))).to eq("SECRET=from-main\n")
      end

      it "skips the seeding with --no-setup" do
        run("--no-setup", "fix", "login", "bug")
        expect(File).not_to exist(File.join(worktree, ".env"))
      end

      it "still creates the worktree with --no-setup" do
        out, = run("--no-setup", "fix", "login", "bug")
        expect(out).to eq("#{worktree}\n")
      end
    end

    describe "--quiet" do
      it "keeps STDERR empty on success when .gitignore needs no warning" do
        File.write(gitignore, ".env\n.worktrees/\n")
        _out, err, = run("-q", "fix", "login", "bug")
        expect(err).to eq("")
      end
    end
  end

  context "without an origin remote" do
    before { seed(with_origin: false) }

    it "falls back to the local default branch" do
      out, _err, status = run("fix", "login", "bug")
      expect([status.success?, out]).to eq([true, "#{worktree}\n"])
    end

    it "says it skipped the fetch" do
      _out, err, = run("fix", "login", "bug")
      expect(err).to include("no origin remote")
    end

    it "reports main as the base in a dry run" do
      _out, err, = run("-n", "fix", "login", "bug")
      expect(err).to match(/base\s+main/)
    end
  end
end
