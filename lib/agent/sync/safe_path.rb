# frozen_string_literal: true

require "digest"
require "json"

module Agent
  module Sync
    # The checks every path built from configuration passes before anything
    # reads, writes or deletes through it. A source's name, `path:` and
    # `local:` become directories under staging, the profile and skills/;
    # without these a name of `../..` or a symlink planted in staging would
    # point a wipe or a prune at somebody else's files.
    #
    # @example
    #   Agent::Sync::SafePath.child!("/work/.sources", "superpowers") #=> "/work/.sources/superpowers"
    #   Agent::Sync::SafePath.child!("/work/.sources", "../home")     # raises ConfigError
    module SafePath
      # @return [Regexp] a character no relative path in a configuration needs
      UNSAFE = /[\\\x00-\x1f]/

      module_function

      # @param value [Object] what the configuration says
      # @return [String] value, when it is a relative path that stays below
      #   wherever it is joined: no leading slash, no `.` or `..`, no empty part
      # @raise [ConfigError] for anything else
      def relative!(value)
        raise ConfigError, "#{value.inspect} is not a relative path inside its directory" unless relative?(value)

        value
      end

      # @param value [Object]
      # @return [Boolean] whether {#relative!} accepts it
      def relative?(value)
        value.is_a?(String) && !value.empty? && !value.match?(UNSAFE) &&
          !value.split("/", -1).intersect?(["", ".", ".."])
      end

      # @param value [Object]
      # @return [Boolean] whether value is one path component: no slash, not `.` or `..`
      def name?(value) = relative?(value) && !value.include?("/")

      # Joins `relative` under `root` one component at a time, refusing a
      # symlink at the root or at any step, so the result is where the
      # configuration says and nowhere a link redirects it.
      #
      # @param root [String]
      # @param relative [String]
      # @return [String] the joined path
      # @raise [ConfigError] for an unsafe relative path or a link on the way
      def child!(root, relative)
        reject_link!(root)
        relative!(relative).split("/").reduce(root) { |dir, name| reject_link!(File.join(dir, name)) }
      end

      # @param path [String]
      # @return [String] path, when it is not a symlink
      # @raise [ConfigError] when it is
      def reject_link!(path)
        raise ConfigError, "#{path} is a symbolic link; agent-sync does not follow links here" if File.symlink?(path)

        path
      end

      # Content read from a source must not reach outside it. The root is a
      # real directory (or file), and every symlink under it points somewhere
      # under it: a repository's own internal links are fine, a link to
      # `~/.ssh` or `/` is not, since the copy into ~/.agents resolves links.
      # A `.git` directory is git's, never installed, and not walked.
      #
      # @param root [String]
      # @param path [String] where the walk is; the root to begin with
      # @return [void]
      # @raise [ConfigError] when root is missing or a link, or anything under it links outside it
      def tree!(root, path = root)
        return link_inside!(root, path) if path != root && File.symlink?(path)

        reject_link!(path)
        return if File.file?(path)
        raise ConfigError, "#{path} is missing, or not a file or directory" unless File.directory?(path)

        (Dir.children(path) - [".git"]).each { tree!(root, File.join(path, it)) }
      end

      # A link to its own folder or one above it stays inside root and still
      # cannot be copied: resolving it leads back to itself without end.
      #
      # @param root [String]
      # @param link [String] a symlink under root
      # @return [void]
      # @raise [ConfigError] when the link points outside root, or at a folder holding it
      def link_inside!(root, link)
        target = File.expand_path(File.readlink(link), File.dirname(link))
        base = File.expand_path(root)
        raise ConfigError, "#{link} links to #{File.readlink(link)}, outside #{root}" unless target.start_with?("#{base}/")
        return unless link_to_ancestor?(link)

        raise ConfigError, "#{link} links to #{File.readlink(link)}, a folder that holds it"
      end

      # @param link [String]
      # @return [Boolean] whether link resolves to a directory that holds it,
      #   or does not resolve at all because it loops
      def link_to_ancestor?(link)
        resolved = File.realpath(link)
        File.directory?(resolved) && "#{File.realpath(File.dirname(link))}/".start_with?("#{resolved}/")
      rescue Errno::ELOOP
        true
      rescue SystemCallError
        false
      end

      # What a path holds, as one string that changes whenever a name, a
      # file's bytes or a link's target under it does.
      #
      # @param path [String]
      # @return [String, nil] nil when nothing is there
      def fingerprint(path)
        return "link:#{File.readlink(path)}" if File.symlink?(path)
        return "file:#{Digest::SHA256.file(path).hexdigest}" if File.file?(path)
        return unless File.directory?(path)

        entries = Dir.children(path).sort.map { [it, fingerprint(File.join(path, it))] }
        "dir:#{Digest::SHA256.hexdigest(JSON.generate(entries))}"
      end

      # What a copy of path would hold: the same as {.fingerprint} for a tree
      # of real files, but following every link and leaving out `.git`, the
      # way {Copier::Tree.copy} does. So a source reached through links and
      # its copy in ~/.agents compare equal exactly when the copy is current.
      #
      # @param path [String]
      # @return [String, nil] nil for a dangling link or a missing path
      def content_fingerprint(path)
        return "file:#{Digest::SHA256.file(path).hexdigest}" if File.file?(path)
        return unless File.directory?(path)

        entries = (Dir.children(path) - [".git"]).sort.map { [it, content_fingerprint(File.join(path, it))] }
        "dir:#{Digest::SHA256.hexdigest(JSON.generate(entries))}"
      end
    end
  end
end
