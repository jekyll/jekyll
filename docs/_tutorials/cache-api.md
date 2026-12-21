---
title: Cache API
author: pathawks
date: 2018-08-17 12:56:24 -0400
---

Jekyll includes a caching API, which is used both internally as well as exposed
for plugins. Plugins can use it to cache the output of slow, deterministic
functions and reuse that output to speed up site generation.

By default, Jekyll stores the cache on disk in `.jekyll-cache/Jekyll/Cache`
inside the site source. The cache persists across builds, but Jekyll clears it
when it detects changes to the site configuration. The location can be changed
with the `cache_dir` configuration option, and `jekyll clean` removes the cache
directory.

Disk caching is disabled automatically in safe mode. You can also disable it
with `disable_disk_cache: true` in `_config.yml` or with the
`--disable-disk-cache` command-line flag. When disk caching is disabled, cached
values stay in memory for the current build only.

## Jekyll::Cache.new(name) → cache

Returns a `Jekyll::Cache` instance for `name`. All Cache instances created with
the same `name` share the same in-memory cache and on-disk directory. Caches
with different names do not share cached objects. You can store an object with
the same key in two different caches without a conflict, so keys do not need to
be globally unique.

If this cache will be used by a gem-packaged plugin, `name` should be the name
of the gem, or the name of the gem followed by `::` and a suffix if the plugin
uses multiple caches. If this cache will be used internally by Jekyll, `name`
should be the name of the class that uses the cache, for example
`"Jekyll::Converters::Markdown"`.

## getset(key) {block}

This is the most common way to use the Cache.

The block is code that takes a long time to compute, but always produces the
same output for a given input, such as converting Markdown to HTML. Use a
String `key` that uniquely identifies the input to the function.

If `key` already exists in the cache, its value is returned and `block` is not
executed. If `key` does not exist, `block` is executed, its result is stored in
the cache, and the result is returned.

```ruby
def cache
  @cache ||= Jekyll::Cache.new("MyPlugin::MarkdownConverter")
end

def convert_markdown_to_html(markdown)
  cache.getset(markdown) do
    expensive_conversion_method(markdown)
  end
end
```

In the example above, `expensive_conversion_method` runs only once for each
unique `markdown` input. Later calls with the same input return the cached
output. Because posts often remain unchanged between builds, this can avoid
repeating expensive work on later builds.

Values stored on disk use Ruby's `Marshal` format, so they must be serializable
with `Marshal` to persist between builds. If a value cannot be serialized, it
remains available only in memory for the current build.

## clear

This clears all cached objects from a particular cache. The cache is emptied
in memory and, when disk caching is enabled, on disk as well. Other named caches
are not affected.

You can also call `Jekyll::Cache.clear` to clear all named caches.

### The following methods will probably only be used in special circumstances

## cache[key] → value

Fetches `key` from the cache and returns its value. Raises an error if `key`
does not exist in memory or on disk.

## cache[key] = value

Stores `value` under `key` in memory. When disk caching is enabled, Jekyll also
writes the value to disk if `Marshal` can serialize it.

## key?(key) → true or false

Returns `true` if `key` exists in memory or, when disk caching is enabled, on
disk. Returns `false` otherwise.

## delete(key)

Removes `key` from the cache and, when disk caching is enabled, deletes its
saved file from disk.
