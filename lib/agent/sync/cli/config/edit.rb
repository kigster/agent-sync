# frozen_string_literal: true

require "rbconfig"
require "shellwords"

module Agent
  module Sync
    module CLI
      module Config
        # Opens the profile's configuration in $EDITOR, then validates what was saved.
        class Edit < Command
          desc "Open the profile's configuration in $EDITOR, then validate it"

          # @param profile [String, nil] a profile other than the default
          # @return [void]
          # @raise [ConfigError] when there is no valid profile, or the edit breaks the schema
          def call(profile: nil, **)
            paths = paths(profile:)
            Sources.new(paths:, reporter:).ready!
            target = paths.config_file
            system(*editor(target), target) || raise(Error, "the editor exited with an error")
            ConfigurationSchema.new(paths.config_schema).check!(target)
            reporter.ok("#{target} is valid")
          end

          private

          # $EDITOR when set; otherwise the desktop's opener, which returns
          # before anything is saved, so only a terminal editor is waited on.
          #
          # @param target [String] the file about to be edited, for the refusal
          # @return [Array<String>] the command line, minus the file
          # @raise [Error] when there is neither
          def editor(target)
            from_env = ENV.fetch("EDITOR", "").strip
            return Shellwords.split(from_env) unless from_env.empty?
            return ["open", "-W", "-t"] if RbConfig::CONFIG["host_os"].include?("darwin")

            raise Error, "set $EDITOR to edit #{target}"
          end
        end
      end
    end
  end
end
