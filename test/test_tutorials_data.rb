# frozen_string_literal: true

require "minitest/autorun"
require "yaml"

class TestTutorialsData < Minitest::Test
  DOCS_DIR = File.expand_path("../docs", __dir__)
  TUTORIALS_DIR = File.join(DOCS_DIR, "_tutorials")
  TUTORIALS_DATA = File.join(DOCS_DIR, "_data", "tutorials.yml")

  def setup
    @sections = YAML.safe_load(File.read(TUTORIALS_DATA))
    @tutorial_files = Dir[File.join(TUTORIALS_DIR, "*.md")].map do |path|
      File.basename(path, ".md")
    end
    @menu_entries = @sections.flat_map { |section| section.fetch("tutorials") }
  end

  def test_every_menu_entry_has_a_tutorial_file
    @menu_entries.each do |entry|
      filename = entry == "home" ? "index" : entry
      assert_includes @tutorial_files, filename,
                      "Tutorials menu entry '#{entry}' has no matching file in docs/_tutorials"
    end
  end

  def test_every_tutorial_file_is_in_the_menu
    missing_entries = (@tutorial_files - ["index"]) - @menu_entries
    assert_empty missing_entries,
                 "Tutorial files are missing from docs/_data/tutorials.yml: #{missing_entries.join(", ")}"
  end
end
