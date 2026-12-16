# frozen_string_literal: true

module Agent
  module Sync
    class Copier
      # What the carry-over did to the files under ~/.agents, so a dry run of
      # the link step can see the tree the real run would find: the paths it
      # vacated (moved or removed) and the paths it filled with a real file.
      #
      # Both are kept as a path inside its parent's real directory, and a
      # link is followed one hop at a time, because the route matters: after
      # config/AGENTS.md moves into AGENTS.md, a link through AGENTS.md
      # reaches the moved file, and a link straight to config/AGENTS.md
      # reaches nothing. File.realpath would send both to the same place.
      #
      # @!attribute [r] vacated
      #   @return [Array<String>] paths left empty
      # @!attribute [r] filled
      #   @return [Array<String>] paths that now hold a real file
      Moves = Data.define(:vacated, :filled) do
        # @return [Moves] nothing moved
        def self.none = new(vacated: [], filled: [])

        # @param path [String]
        # @return [String] path with its parent directory resolved, the form
        #   every entry is kept and compared in
        def self.spot(path)
          File.join(File.realpath(File.dirname(path)), File.basename(path))
        rescue SystemCallError
          File.expand_path(path)
        end

        # @param from [String] a file that is moved away, or removed
        # @param to [String, nil] where it went, nil when it was removed
        # @return [Moves] these moves and that one
        def with(from:, to: nil)
          self.class.new(vacated: vacated + [self.class.spot(from)], filled: filled + [to].compact.map { self.class.spot(it) })
        end

        # @return [Boolean] whether nothing moved
        def none? = vacated.empty? && filled.empty?

        # File.exist?, as it would answer once these moves have happened.
        #
        # @param path [String]
        # @return [Boolean]
        def exist?(path)
          return File.exist?(path) if none?

          hop_limit.times do
            spot = self.class.spot(path)
            return true if filled.include?(spot)
            return false if vacated.include?(spot)
            return File.exist?(path) unless File.symlink?(path)

            # Relative to the directory the link really sits in, as the kernel
            # resolves it: through a linked directory, .. leads somewhere else.
            path = File.expand_path(File.readlink(path), File.dirname(spot))
          end
          false
        end

        private

        # How many links to follow before giving up, as the kernel does
        # (SYMLOOP_MAX). File.exist? answers false for a loop, and so does this.
        #
        # @return [Integer]
        def hop_limit = 40
      end
    end
  end
end
