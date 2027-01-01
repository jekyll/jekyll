# frozen_string_literal: true

module Jekyll
  module Converters
    class Scss
      # Include Sass directories from the selected theme and its optional parent.
      # The child theme stays ahead of its parent, matching layout and include
      # precedence. This keeps parent partials available without a separate
      # jekyll-sass-converter release.
      alias_method :sass_load_paths_without_parent_themes, :sass_load_paths

      def sass_load_paths
        paths = sass_load_paths_without_parent_themes
        return paths unless site.respond_to?(:themes)

        site.themes.each do |configured_theme|
          paths << configured_theme.sass_path if configured_theme.sass_path
        end
        paths.uniq.select { |path| File.directory?(path) }
      end
    end
  end
end
