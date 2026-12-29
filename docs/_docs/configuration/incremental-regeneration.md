---
title: Default Configuration
permalink: "/docs/configuration/incremental-regeneration/"
---

## Incremental Regeneration
<div class="note warning">
  <h5>Incremental regeneration is still an experimental feature</h5>
  <p>
    While incremental regeneration will work for the most common cases, it will
    not work correctly in every scenario. Please be extremely cautious when
    using the feature, and report any problems not listed below by
    <a href="https://github.com/jekyll/jekyll/issues/new">opening an issue on GitHub</a>.
  </p>
</div>

Incremental regeneration helps shorten build times by only generating documents
and pages that were updated since the previous build. It does this by keeping
track of both file modification times and inter-document dependencies in the
`.jekyll-metadata` file.

Jekyll tracks layouts, includes (using the {% raw %}`{% include %}`{% endraw %}
tag), and access to `site.data`. Adding, editing, or deleting a data file
regenerates pages and documents that read `site.data`, even if they only use
another data file. This also applies when a layout or include reads the data.

Plain references to other documents, such as iterating over `site.posts` on
a post listing page, are not tracked as dependencies.

To remedy some of these shortfalls, putting `regenerate: true` in the front-matter
of a document will force Jekyll to regenerate it regardless of whether it has been
modified. Note that this will generate the specified document only; references
to other documents' contents will not work since they won't be re-rendered.

Incremental regeneration can be enabled via the `--incremental` flag (`-I` for
short) from the command-line or by setting `incremental: true` in your
configuration file.
