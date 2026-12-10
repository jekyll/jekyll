# frozen_string_literal: true

module Jekyll
  module LayoutOutputs
    attr_accessor :layout_outputs

    def layout_variants
      return {} unless renderer.layouts.equal?(site.layouts)

      formats = site.layout_formats.fetch(data["layout"].to_s, {})
      formats.size > 1 && formats.value?(site.layouts[data["layout"].to_s]) ? formats : {}
    end

    def additional_layouts
      primary = site.layouts[data["layout"].to_s]
      primary_path = destination(site.dest)
      layout_variants.reject do |extension, layout|
        layout.equal?(primary) || layout_destination(site.dest, extension) == primary_path
      end
    end

    def layout_destination(base, extension)
      path = destination(base)
      suffix = File.extname(path)
      "#{path.delete_suffix(suffix)}#{extension}"
    end

    def destination_paths(base)
      [destination(base)] + additional_layouts.keys.map { |ext| layout_destination(base, ext) }
    end

    def write_layout_outputs(base)
      (layout_outputs || {}).each do |extension, content|
        path = layout_destination(base, extension)
        FileUtils.mkdir_p(File.dirname(path))
        File.write(path, content, :mode => "wb")
      end
    end
  end
end
