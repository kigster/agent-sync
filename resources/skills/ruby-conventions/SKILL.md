---
name: ruby-conventions
description: "Ruby conventions: how to lay out and version a gem, YARD comment style, frozen_string_literal, standardrb rather than rubocop, and running a multi-process application locally through an explicit process definition rather than Foreman. Use when writing or reviewing Ruby, starting a new gem, setting up a Gemfile or justfile, or wiring up local processes for a Ruby project."
---

# Ruby

## SOLID Principles and File Naming Conventions in Ruby

### Part 1: SOLID Principles in Ruby

SOLID is an acronym for five design principles that make software easier to maintain, test, and scale.

* **S — Single Responsibility Principle (SRP)**

  * **Rule:** A class should have only one reason to change (one job).
  * **In Ruby:** Keep models slim by extracting business logic into Service Objects, Form Objects, or Presenters rather than stuffing everything into one class.

* **O — Open/Closed Principle (OCP)**

  * **Rule:** Software entities should be open for extension, but closed for modification.
  * **In Ruby:** Use polymorphism, duck typing, or modules instead of modifying existing `if/else` or `case` statements when adding new behavior.

* **L — Liskov Substitution Principle (LSP)**

  * **Rule:** Subclasses must be substitutable for their base classes without breaking the program.
  * **In Ruby:** Ensure subclasses honor the contract of the parent class—returning the same data types and avoiding unexpected exceptions on inherited methods.

* **I — Interface Segregation Principle (ISP)**

  * **Rule:** Clients should not be forced to depend on methods they do not use.
  * **In Ruby:** Since Ruby lacks formal interfaces, break large modules into small, focused `Module` mixins so classes only `include` the exact behavior they need.

* **D — Dependency Inversion Principle (DIP)**

  * **Rule:** Depend on abstractions, not concretions.
  * **In Ruby:** Pass dependencies into a class via `initialize` (Dependency Injection) rather than hardcoding class names inside methods, making components easy to swap or mock in tests.

---

### Part 2: Ruby File Naming Conventions

Ruby (and frameworks like Rails via Zeitwerk) relies heavily on predictable naming so files autoload cleanly.

| Element                 | Convention                          | Example Code                       | Expected File Path             |
| :---------------------- | :---------------------------------- | :--------------------------------- | :----------------------------- |
| **File & Folder Names** | `snake_case`                        | —                                  | `user_profile.rb`              |
| **Classes & Modules**   | `CamelCase` (PascalCase)            | `class OrderProcessor`             | `order_processor.rb`           |
| **Acronyms**            | Treated as words or uppercase       | `class HTMLParser` or `HtmlParser` | `html_parser.rb`               |
| **Namespaces**          | Nested folders matching modules     | `module Billing; class Invoice`    | `billing/invoice.rb`           |
| **Specs / Tests**       | Mirror app path + `_spec` / `_test` | `describe OrderProcessor`          | `spec/order_processor_spec.rb` |

### Key Rules to Remember

1. **One primary class/module per file:** Match the file name directly to the class or module defined inside it.
2. **Directories map to namespaces:** Every `::` in a constant name corresponds to a `/` directory level (e.g., `Admin::Users::Exporter` lives in `admin/users/exporter.rb`).
3. **Avoid hyphens in file names:** Use underscores (`my_gem.rb`), as hyphens represent nested namespaces in Ruby gem conventions (`my-gem` implies `My::Gem` in `lib/my/gem.rb`).

## Always use Zeitwerk

Do use the **[Zeitwerk](https://github.com/fxn/zeitwerk "Zeitwerk Ruby gem GitHub")** code loader in a standalone Ruby project or gem, first install it via `gem install zeitwerk` (or add `gem "zeitwerk"` to your `Gemfile`). 

In your main entry file, require the library, instantiate a loader, point it to your root source directory, and call `setup`—for example: 

```ruby
require "zeitwerk"
loader = Zeitwerk::Loader.new
loader.push_dir("lib")
loader.setup
```

or simply 

```ruby
Zeitwerk::Loader.for_gem.setup
```

inside a gem's main file. As long as your file paths match your constant names in `snake_case` (e.g., `lib/billing/invoice.rb` defining `Billing::Invoice`), Zeitwerk will automatically lazy-load classes and modules on demand without manual `require` statements.

For abbreviations such as: CLI, ANSI, API, etc name the modules in all capital letters, and for each abbreviation inform Zietwerk about this exception:

```ruby
require "zeitwerk"

loader = Zeitwerk::Loader.new # or Zeitwerk::Loader.for_gem
loader.push_dir("lib")
loader.inflector.inflect(
  "api"  => "API",
  "html" => "HTML",
  "uuid" => "UUID",
  "oauth_client" => "OAuthClient"
)
loader.setup
```

In Rails application, it's a bit different:

```ruby
# config/initializers/inflections.rb
ActiveSupport::Inflector.inflections(:en) do |inflect|
  inflect.acronym "API"
  inflect.acronym "HTML"
  inflect.acronym "UUID"
  inflect.acronym "OAuth" # ActiveSupport automatically handles OAuthClient
end
```

In Rails, you can also use `config/initializers/zeitwerk.rb` to define those:

```ruby
# config/initializers/zeitwerk.rb

Rails.autoloaders.each do |autoloader|
  autoloader.inflector.inflect(
    "api"  => "API",
    "html" => "HTML",
    "uuid" => "UUID"
  )
end
```

### Testing Zeitwerk Compliance in CI & Specs

Calling `eager_load` on your Zeitwerk loader in a test or Rake task forces Ruby to load every file in your project immediately, throwing a `Zeitwerk::NameError` if any file path doesn't match its constant name.

### 1. In a Rails Application (RSpec / Minitest)

In Rails, Zeitwerk is only eager-loaded in `production` by default. Add a test that triggers `Zeitwerk::Loader.eager_load_all` so CI catches naming issues before deployment:

```ruby
# spec/zeitwerk_spec.rb
require "rails_helper"

RSpec.describe "Zeitwerk compliance" do
  it "eager loads all files without NameError" do
    expect { Zeitwerk::Loader.eager_load_all }.not_to raise_error
  end
end
```

### 2. In a Standalone Ruby App or Gem

If you set up your own loader (e.g., `MyGem::LOADER = Zeitwerk::Loader.for_gem`), call `eager_load(force: true)` on that instance in your test suite. Passing `force: true` ensures it runs even if the loader doesn't have eager loading enabled by default:

```ruby
# spec/zeitwerk_spec.rb
require "spec_helper"

RSpec.describe "Zeitwerk compliance" do
  it "eager loads all files without NameError" do
    expect { MyGem::LOADER.eager_load(force: true) }.not_to raise_error
  end
end
```

### 3. As a Standalone Rake Task (For CI)

If you want a fast check you can run directly in CI (e.g., `bundle exec rake zeitwerk:check`) without booting your entire test framework:

```ruby
# Rakefile
namespace :zeitwerk do
  desc "Verify all files match Zeitwerk naming conventions"
  task :check do
    require_relative "lib/my_gem"
    MyGem::LOADER.eager_load(force: true)
    puts "Zeitwerk check passed!"
  end
end
```

*(In Rails, a built-in `bin/rails zeitwerk:check` command is already included out of the box.)*

## Ruby Gems

I develop many Ruby projects as Ruby Gems. Many of them open source, some of them are private.

#### **Ruby Rakefile for a Gem**

If working on a gem, always use the following default Rakefile unless requested otherwise.

Always generate CHANGELOG.md using ruby gem https://github.com/github-changelog-generator/github-changelog-generator and ask if you should bump the gem's version as follows (according to the rules of [SemVar](https://semver.org/)

- Small changes, bug fixes: patch version increment
- Large fixes, some new features, multiple PRs, backwards compatible — minor version
- Big changes, some backwards incompatiblity, major refactors, CLI flag changes, etc. — major version.

The Rakefile for a Ruby Gem must look like so (replace {TITLE}, {DESCRIPTION} and {OTHER MARKDOWN FILES} with actual values:
```ruby
# frozen_string_literal: true

require "bundler/gem_tasks"
require "rspec/core/rake_task"
require "timeout"
require "yard"

def shell(*args)
  puts "running: #{args.join(" ")}"
  system(args.join(" "))
end

task :clean do
  shell("rm -rf pkg/ tmp/ coverage/ doc/ ")
end

task gem: [:build] do
  shell("gem install pkg/*")
end

task permissions: [:clean] do
  # One traversal replaces a six-level glob chain that printed "No such file
  # or directory" for every level this project does not have, skipped dotfiles
  # entirely, and silently stopped at depth six. .git is pruned — its objects
  # have no business being group-readable.
  shell("find . -path ./.git -prune -o -type d -exec chmod o+rx,g+rx {} + -o -type f -exec chmod o+r,g+r {} +")
end

task build: :permissions

YARD::Rake::YardocTask.new(:doc) do |t|
  t.files = %w[lib/**/*.rb exe/*.rb - README.md LICENSE.txt CHANGELOG.md {OTHER MARKDOWN FILES} ]
  t.options.unshift("--title", '"{TITLE}— {DESCRIPTION}`}"')
  t.after = -> { exec("open doc/index.html") } if RUBY_PLATFORM =~ /darwin/
end

RSpec::Core::RakeTask.new(:spec)

task default: :spec
```
## Ruby Syntax

Use 2-spaces indentation always.

Aggressively take advantage of the most recent language features available in Ruby 4 or introduced recently, such as pattern matching, etc.

Use the gem `concurrent-ruby` for any concurrency primitives.

### Value objects: `Data.define`, not Struct

For any immutable value object, use `Data.define` — not `Struct.new`, not `OpenStruct`, and not a hand-rolled class of attr_readers. 

`Data` instances are frozen by construction, keyword-initialized, compare by value, and support non-mutating updates via `#with`. Reach for `Struct` only when mutability is genuinely required (rare), and say why in a comment when you do.

```ruby
Result = Data.define(:id, :stored) do
  def stored? = stored
end
Result.new(id: 42, stored: true)
```

### Accessors, not raw instance variables

Read and write state through `attr_reader` / `attr_accessor`, not through `@ivar` scattered across the class. Assign `@ivar` in **one** place — `initialize` — and everywhere else go through the accessor.

Make the accessor `private` when it is internal; that costs nothing and still gives you one named place to put a default, a memo, or a `nil` guard later. A typo'd `@wrokspace` is silently `nil`; a typo'd `wrokspace` raises `NoMethodError` at the call site, which is the whole point.

```ruby
class VersionBumper
  def initialize(workspace: Workspace.new, out: $stdout)
    @workspace = workspace
    @out       = out
  end

  private

  # @return [Workspace] the ecosystem checkout being rewritten
  attr_reader :workspace

  # @return [IO] where report output goes
  attr_reader :out
end
```

Exceptions, both narrow: memoization (`@cache ||= ...`) and a `Data`/`Struct` member, which already is an accessor.

### Documentation: YARD, always

Every **new** Ruby module, class, method, and `attr_accessor`/`attr_reader`/`attr_writer` must be documented in [YARD](https://yardoc.org) style. This is the deliberate middle ground: the code stays readable and unpolluted by Sorbet or RBS, yet IDEs (RubyMine, Solargraph/VS Code) read the tags and infer parameter and return types from them.

Rules:

- Start with untagged prose describing what the thing does (1–3 lines). Note: YARD has **no `@description` tag** — the leading untagged prose *is* the description. Never invent a `@description` tag.
- Then tags: `@param name [Type] description` for every parameter, `@return [Type] description` for every meaningful return, `@raise [ErrorClass]` where applicable, `@yield`/`@yieldparam` for blocks.
- Type syntax: `[String, nil]`, `[Boolean]`, `[Array<Symbol>]`, `[Hash{Symbol => Object}]`, `[self]`, `[void]`.
- Use `@example` liberally on any non-trivial public API — a 3–6 line runnable-looking snippet teaches faster than prose.
- Document constants with a one-line comment above them. Never use splatted `attr_reader(*LIST)` — YARD cannot document it; list attributes explicitly.
- When touching an existing file whose comments are plain prose, upgrade them: keep the prose as the description and add the missing `@param`/`@return` tags beneath it.
- `bundle exec yard stats --list-undoc` is the acceptance test; new code should not lower the coverage percentage.

```ruby
# Whether a host is covered by the allowlist. "example.com" matches
# exactly; "*.example.com" matches subdomains but not the apex.
#
# @example
#   definition.allowed_host?("hooks.agentica.group")  # => true
#
# @param host [String] lowercase hostname to test
# @return [Boolean]
def allowed_host?(host)
```
### Gem Dependencies

When working on a project without Rails (we call it "pure Ruby") you are to utilize extensively the gems from the [dry-rb collection](https://dry-rb.org). In particular alwaays prefer monad-style programming using dry-monads and transactions, with strict dry-types, dry-schema and dry-validations. Use dry-cli for any CLI based tool with commands and subcommands. Always build a super-class subcommand that's abstract, but which provides concret commands with common tooling such as input / output helpers using `TTY::Box.info()` as well as `error()` and `warn`() which are always printed to STDERR, while any actual processing output is printed to STDOUT so that the CLI gem can be used in a piped chain.

For simple TTY interactions you can use gems from the collection [tty-toolkit](https://ttytoolkit.org/). For challenging and complicated TTY user interfaces where positioning, color, are important — you are to skip TTY Toolkit (unless it fits some requirements) and take a full advantage of the gem `ratatui_ruby` baseds on the [Rust Library](https://ratatui.rs/) which provides for extremely rich TTY interfaces.

For any Ruby CLI that performs multiple concurrent tasks please leverate `TTY::Spinner` ruby gem and class, which provides both the primitives for multi-threading and effective display of concurrent operations.

Always add and install rubocop gem, rubocop-rspec, rubocop-rake, and copy `.rubocop.yml` from `${HOME}`. Always install [relaxed rubocop styles](https://relaxed.ruby.style/) as overrides.

When writing `specs`, use the latest RSpec syntax conventions. Do not ever use local variables, but instead use`0let(:var)`. If the variable must be created, but may not be referenced, use let!(:var). Instead of having many 3-line `it` statements:

```ruby
# do not do that please
it 'should be positive' do
 expect(response.code).to eq(200)
end
```

Instead, use the newer style, and especially use as much as possible the amazing gem `rspec-its` which allows you to shorten checks to a single line such as

```ruby
describe 'when this is so' do
  subject { some_object }

  # always blank line after subject
  its(:property).should be_nil
  its("child.property").is_expected to eq(1)
end
```

Also, it's less preferrable to use `should`, `should_not`. It's best to use `it { is_expected.to ... }`

So the new format is:

```ruby
 require 'rspec'
 require 'rspec/its'

 describe 'HTTP response' do
  subject(:response)
  
  # first convention — using it { } without the text description
  it { is_expected.to } be_a_kind_of(ActionDispatch::Response)

  # second convention: test properties of the subject using rspec-its gem
  its(:code).to eql(200)
  its(:body).not_to be_nil
 end
```

As you see it allows testing many more properties in a much more compact way. Please familiarize yourself with [rspec-its](https://github.com/rspec/rspec-its).

#### Test Coverage

Always use `simplecov` gem together with `coverage-badge` gems. Add the following to the `spec_helper.rb` at the very top to enable both:

```ruby
require "simplecov"
require "coverage/badge"

SimpleCov.start do
  minimum_coverage 95
  add_filter "/spec/"
  self.formatters = SimpleCov::Formatter::MultiFormatter.new(
    [
      SimpleCov::Formatter::HTMLFormatter,
      Coverage::Badge::Formatter
    ]
  )
end

SimpleCov.at_exit do
  SimpleCov.result.format!
  # rubocop: disable RSpec/Output
  puts "Coverage: #{SimpleCov.result.covered_percent.round(2)}%"
  # rubocop: enable RSpec/Output
  FileUtils.mkdir_p("docs/badges")
  FileUtils.mv("coverage/badge.svg", "docs/badges/coverage_badge.svg")
end
```

Then include the SVG file at the top of the `README.md`.

## Running a Multi-Process Application Locally

Use [mprocs](https://github.com/pvolok/dekit), installed with Homebrew, to run an application that is more than one process. Do not use Foreman.

```ruby
brew 'mprocs'
```

mprocs is configured by an `mprocs.yaml` at the root of the repository and gives each process its own scrollable pane, rather than interleaving every process into one stream. That is what keeps a backend stack trace readable while a frontend build is also talking.

The common case is a bare command string per process:

```yaml
procs:
  puma: bundle exec puma -C config/puma.rb
  sidekiq: bundle exec sidekiq -C config/sidekiq.yml
  css: bun run watch:css
  js: bun run build:js:schema-viewer && sleep 10000000
  browser: sleep 3 && open http://localhost:3000 && sleep 10000000
  logs: tail -f log/development.log
```

Two idioms worth copying from that example. A one-shot command gets `&& sleep 10000000` so its pane stays alive and its output stays readable instead of the process vanishing the moment it succeeds. And a `browser` proc that sleeps briefly and then opens the URL saves reaching for the mouse on every boot.

### The object form, for anything a bare string cannot express

```yaml
procs:
  api:
    shell: bundle exec hanami server
    cwd: hanami
  frontend:
    shell: pnpm run dev
    cwd: frontend
    stop: SIGTERM
```

- `shell` (a string) or `cmd` (an array), exactly one of the two
- `cwd` sets the working directory, which is what a monorepo with more than one deployable tree needs. The prefix `<CONFIG_DIR>` expands to the directory holding the config, so paths do not depend on where mprocs was invoked from
- `env`, `add_path`, `autostart` (default true), `autorestart` (default false)
- `stop` is how the process is stopped by `x` and on quit: `SIGINT`, `SIGTERM`, `SIGKILL`, `hard-kill`, `{send-keys: [...]}` or `{cmd: "docker compose down"}`

Because mprocs owns starting and stopping, it is also the answer to the "Ctrl-C left a server holding the port" problem. Do not hand-roll process-group signalling in a task runner when mprocs already does it.

Default keys: `q` quits and soft-kills everything, `Q` force quits, `C-a` moves focus between the process list and the output pane, `j`/`k` or the arrows select a process, `x` stops the selected one and `s` starts it again.

### Do not use Foreman, and beware the scaffolds that install it

Rails and Hanami both scaffold a `Procfile.dev` plus a `bin/dev` that runs Foreman. Hanami's generated `bin/dev` is worth reading before anything invokes it:

```sh
if ! gem list foreman -i --silent; then
  echo "Installing foreman..."
  gem install foreman
fi
```

That installs a gem into the developer's global gem set as a side effect of booting a server. It mutates state outside the project and makes the command behave differently on the second machine. Replace `bin/dev` and `Procfile.dev` with `mprocs.yaml` and have `just dev` call mprocs.

If a generated `Procfile.dev` has to stay for a deployment target that requires it, it must not be the thing a developer runs. mprocs can read one directly with `mprocs --procfile Procfile.dev` when that is genuinely the single source of truth.
