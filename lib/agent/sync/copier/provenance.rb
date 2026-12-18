# frozen_string_literal: true

require "fileutils"
require "json"

module Agent
  module Sync
    class Copier
      # What the copy step put into ~/.agents/skills and ~/.agents/plugins, and
      # what each looked like when it did. The record lives in ~/.agents beside
      # what it describes.
      #
      # It is what lets a profile take a skill away. The sources build prunes
      # the work directory, but ~/.agents holds copies, and a copy nobody
      # recorded may be somebody's own. So only an item this installer copied,
      # still exactly as it copied it, is removed when the work directory no
      # longer has it. An edited one is reported and left, and an item that
      # was there before agent-sync recorded anything is never touched.
      class Provenance
        # @return [String] the record's name inside ~/.agents
        FILE = ".agent-sync-copies.json"

        # @param agents [String] the ~/.agents directory
        # @return [Provenance] the record on disk, or an empty one
        # @raise [ConfigError] when the record is not a JSON object of strings
        def self.load(agents)
          file = File.join(agents, FILE)
          SafePath.reject_link!(file)
          data = File.file?(file) ? JSON.parse(File.read(file)) : {}
          raise ConfigError, "#{file} is not a record agent-sync wrote" unless data.is_a?(Hash) && data.values.all?(String)

          new(file, data)
        rescue JSON::ParserError
          raise ConfigError, "#{file} is not a record agent-sync wrote"
        end

        # @param file [String] where {#save} writes
        # @param data [Hash{String => String}] "skills/name" => fingerprint
        def initialize(file, data = {})
          @file = file
          @data = data
        end

        # @param label [String] "skills" or "plugins"
        # @param target [String] the copy just made under ~/.agents/label
        # @return [void]
        def record(label, target) = data["#{label}/#{File.basename(target)}"] = SafePath.fingerprint(target)

        # @param label [String]
        # @return [void]
        def clear(label) = data.delete_if { |key, _| key.start_with?("#{label}/") }

        # @param label [String]
        # @param wanted [Array<String>] the names the work directory has now
        # @return [Array<String>] names recorded under `label` that it no longer has, sorted
        def retired(label, wanted)
          data.keys.select { it.start_with?("#{label}/") }.map { File.basename(it) }.reject { wanted.include?(it) }.sort
        end

        # @param label [String]
        # @param target [String] ~/.agents/label/name
        # @return [Boolean] whether it is still exactly what this installer copied
        def unchanged?(label, target) = data["#{label}/#{File.basename(target)}"] == SafePath.fingerprint(target)

        # @param label [String]
        # @param name [String]
        # @return [void]
        def forget(label, name) = data.delete("#{label}/#{name}")

        # @return [void]
        def save
          return if data.empty? && !File.exist?(file)

          FileUtils.mkdir_p(File.dirname(file))
          File.write(file, JSON.pretty_generate(data.sort.to_h))
        end

        private

        # @return [String]
        attr_reader :file

        # @return [Hash{String => String}]
        attr_reader :data
      end
    end
  end
end
