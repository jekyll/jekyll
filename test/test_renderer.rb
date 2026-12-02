# frozen_string_literal: true

require "helper"

class TestRenderer < JekyllUnitTest
  def render(page)
    Jekyll::Renderer.new(@site, page, @payload).run
  end

  def page_with(content, data = {})
    page = PageWithoutAFile.new(@site, @site.source, "", "test.html")
    page.content = content
    page.data = data
    page
  end

  context "rendering several documents with one payload" do
    setup do
      clear_dest
      @site = fixture_site
      @site.layouts = {
        "simple" => Layout.new(@site, source_dir("_layouts"), "simple.html"),
      }
      @payload = @site.site_payload
    end

    should "not leak a rendered layout's content into the next document" do
      render(page_with("ONE", "layout" => "simple"))

      assert_equal "[]", render(page_with("[{{ content }}]"))
    end
  end
end
