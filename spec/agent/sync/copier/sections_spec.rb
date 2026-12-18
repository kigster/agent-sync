# frozen_string_literal: true

RSpec.describe Agent::Sync::Copier::Sections do
  subject(:merged) { described_class.merge(base, additions) }

  let(:base) { "# Generic\n\nintro\n\n## Tone\n\nterse\n\n### Detail\n\nsmall\n\n## Tests\n\nalways\n" }
  let(:text) { merged.first }
  let(:replaced) { merged.last }

  describe "additions with headings of their own" do
    let(:additions) { "# Personal\n\n## Pets\n\ncats\n" }

    it { expect(text).to eq("#{base.rstrip}\n\n#{additions.strip}\n") }
    it { expect(replaced).to eq([]) }
  end

  describe "additions that repeat a heading" do
    let(:additions) { "## Tone\n\nwarm\n" }

    it { expect(text).to eq("# Generic\n\nintro\n\n## Tests\n\nalways\n\n## Tone\n\nwarm\n") }
    it("removes the subsections too") { expect(text).not_to include("Detail", "terse") }
    it { expect(replaced).to eq(%w[Tone]) }
  end

  describe "additions that repeat the last heading" do
    let(:additions) { "## Tests\n\nsometimes\n" }

    it { expect(text).to eq("# Generic\n\nintro\n\n## Tone\n\nterse\n\n### Detail\n\nsmall\n\n## Tests\n\nsometimes\n") }
  end

  describe "a heading inside a fenced block" do
    let(:base) { "# Generic\n\n```markdown\n## Tone\n```\n\n## Tone\n\nterse\n" }
    let(:additions) { "## Tone\n\nwarm\n" }

    it("is text, not a heading") { expect(text).to eq("# Generic\n\n```markdown\n## Tone\n```\n\n## Tone\n\nwarm\n") }
  end

  describe "a heading with closing hashes" do
    let(:additions) { "## Tone ##\n\nwarm\n" }

    it { expect(replaced).to eq(%w[Tone]) }
  end

  describe "empty additions" do
    let(:additions) { "" }

    it { expect(text).to eq(base) }
  end
end
