# frozen_string_literal: true

module Jekyll
  class LayoutReader
    attr_reader :site

    def initialize(site)
      @site = site
      @layouts = {}
      @formats = {}
    end

    def read
      layout_entries.each do |layout_file|
        register_layout(layout_file, layout_directory)
      end

      theme_layout_entries.each do |layout_file|
        register_layout(layout_file, theme_layout_directory)
      end

      @formats.each do |name, formats|
        @layouts[name] = formats[".html"] || @layouts[name] if formats.size > 1
      end
      site.layout_formats = @formats
      @layouts
    end

    def layout_directory
      @layout_directory ||= site.in_source_dir(site.config["layouts_dir"])
    end

    def theme_layout_directory
      @theme_layout_directory ||= site.theme.layouts_path if site.theme
    end

    private

    def register_layout(file, directory)
      name = layout_name(file)
      extension = File.extname(file)
      formats = (@formats[name] ||= {})
      return if formats.key?(extension)

      formats[extension] = Layout.new(site, directory, file)
      @layouts[name] ||= formats[extension]
    end

    def layout_entries
      entries_in layout_directory
    end

    def theme_layout_entries
      theme_layout_directory ? entries_in(theme_layout_directory) : []
    end

    def entries_in(dir)
      entries = []
      within(dir) do
        entries = EntryFilter.new(site).filter(Dir["**/*.*"])
      end
      entries
    end

    def layout_name(file)
      file.split(".")[0..-2].join(".")
    end

    def within(directory)
      return unless File.exist?(directory)

      Dir.chdir(directory) { yield }
    end
  end
end
