# frozen_string_literal: true

require "helper"
require "tmpdir"

class TestLayoutFormats < JekyllUnitTest
  def setup
    @root = Dir.mktmpdir("jekyll-layout-formats")
    @source = File.join(@root, "source")
    @dest = File.join(@root, "destination")
    FileUtils.mkdir_p(@source)
    write_source("_layouts/event.html", "---\n---\nHTML:{{ content }}")
    write_source("_layouts/event.ical", "---\n---\nICAL:{{ content }}")
    write_source("event.md", "---\nlayout: event\n---\nHello")
  end

  def teardown
    FileUtils.remove_entry(@root)
  end

  def write_source(path, content)
    path = File.join(@source, path)
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, content)
  end

  def build(options = {})
    config = { "source" => @source, "destination" => @dest, "quiet" => true, "plugins" => [] }
    @site ||= Jekyll::Site.new(Jekyll.configuration(config.merge(options)))
    @site.process
    @site
  end

  def result(path)
    path = File.join(@dest, path)
    assert_path_exists path, Dir.glob(File.join(@dest, "**", "*")).join(", ")
    File.read(path)
  end

  def test_page_renders_both_layout_formats
    build
    assert_includes result("event.html"), "HTML:<p>Hello</p>"
    assert_includes result("event.ical"), "ICAL:<p>Hello</p>"
    assert_equal "/event.html", @site.pages.find { |page| page.name == "event.md" }.url
  end

  def test_posts_and_output_collections_render_both_formats
    write_source("_posts/2020-01-02-example.md", "---\nlayout: event\n---\nPost")
    write_source("_events/meeting.md", "---\nlayout: event\n---\nCollection")
    build("collections" => { "events" => { "output" => true } })
    assert_includes result("2020/01/02/example.ical"), "ICAL:<p>Post</p>"
    assert_includes result("events/meeting.ical"), "ICAL:<p>Collection</p>"
  end

  def test_pretty_permalink_uses_sibling_index_files
    write_source("event.md", "---\nlayout: event\npermalink: /meeting/\n---\nHello")
    build
    assert_includes result("meeting/index.html"), "HTML:"
    assert_includes result("meeting/index.ical"), "ICAL:"
  end

  def test_format_specific_parent_layouts_and_data_are_isolated
    write_source("_layouts/event.html",
                 "---\nlayout: outer\nlabel: html\n---\n{{ layout.label }}:{{ content }}")
    write_source("_layouts/event.ical",
                 "---\nlayout: outer\nlabel: ical\n---\n{{ layout.label }}:{{ content }}")
    write_source("_layouts/outer.html", "---\n---\nHTML[{{ content }}]")
    write_source("_layouts/outer.ical", "---\n---\nICAL[{{ content }}]")
    build
    assert_includes result("event.html"), "HTML[html:<p>Hello</p>"
    assert_includes result("event.ical"), "ICAL[ical:<p>Hello</p>"
  end

  def test_single_layout_does_not_create_an_additional_file
    File.delete(File.join(@source, "_layouts/event.html"))
    build
    assert_includes result("event.html"), "ICAL:"
    refute_path_exists File.join(@dest, "event.ical")
  end

  def test_layout_false_disables_additional_outputs
    write_source("event.md", "---\nlayout: false\n---\nHello")
    build
    assert_includes result("event.html"), "<p>Hello</p>"
    refute_path_exists File.join(@dest, "event.ical")
  end

  def test_nested_layout_names_keep_their_formats
    write_source("_layouts/nested/event.html", "---\n---\nHTML:{{ content }}")
    write_source("_layouts/nested/event.ical", "---\n---\nICAL:{{ content }}")
    write_source("event.md", "---\nlayout: nested/event\n---\nHello")
    build
    assert_includes result("event.ical"), "ICAL:"
  end

  def test_incremental_build_restores_missing_secondary_output
    build("incremental" => true)
    File.delete(File.join(@dest, "event.ical"))
    build
    assert_includes result("event.ical"), "ICAL:"
  end

  def test_removed_layout_output_is_cleaned_on_incremental_build
    build("incremental" => true)
    assert_path_exists File.join(@dest, "event.ical")
    File.delete(File.join(@source, "_layouts/event.ical"))
    build
    refute_path_exists File.join(@dest, "event.ical")
  end

  def test_secondary_output_participates_in_conflict_detection
    write_source("event.ical", "existing static data")
    build
    assert Jekyll::Commands::Doctor.conflicting_urls(@site)
  end

  def test_parent_without_matching_extension_is_used_as_fallback
    write_source("_layouts/event.ical", "---\nlayout: outer\n---\nICAL:{{ content }}")
    write_source("_layouts/outer.html", "---\n---\nWRAPPER[{{ content }}]")
    build
    assert_includes result("event.ical"), "WRAPPER[ICAL:<p>Hello</p>"
  end

  def test_explicit_primary_extension_is_not_overwritten
    write_source("event.md", "---\nlayout: event\npermalink: /meeting.ical\n---\nHello")
    build
    assert_includes result("meeting.ical"), "HTML:<p>Hello</p>"
    refute_includes result("meeting.ical"), "ICAL:"
  end

  def test_secondary_layout_change_triggers_incremental_render
    build("incremental" => true)
    layout = File.join(@source, "_layouts/event.ical")
    write_source("_layouts/event.ical", "---\n---\nCHANGED:{{ content }}")
    File.utime(Time.now + 2, Time.now + 2, layout)
    build
    assert_includes result("event.ical"), "CHANGED:<p>Hello</p>"
  end

  def test_custom_renderer_layout_collection_disables_automatic_outputs
    build
    page = @site.pages.find { |item| item.name == "event.md" }
    page.renderer.layouts = @site.layouts.dup
    page.renderer.run
    assert_empty page.layout_outputs
    assert_equal [page.destination(@dest)], page.destination_paths(@dest)
  end

  def test_missing_layout_is_not_reused_as_an_incremental_dependency
    build("incremental" => true)
    removed = File.join(@source, "_layouts/event.ical")
    File.delete(removed)
    build
    page = @site.pages.find { |item| item.name == "event.md" }
    source = @site.in_source_dir(page.relative_path)
    refute_includes @site.regenerator.metadata[source]["deps"], removed
  end
end
