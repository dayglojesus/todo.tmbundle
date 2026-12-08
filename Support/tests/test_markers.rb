#!/usr/bin/env ruby
# TASK marker: GitHub-style `- [ ]` checkboxes appear in the TODO list.
# Stubs TextMate support + prefs, loads the real settings.rb. No TextMate needed.
# Run: ruby Support/tests/test_markers.rb
require 'fileutils'
require 'tmpdir'

tm = Dir.mktmpdir
FileUtils.mkdir_p(File.join(tm, 'lib', 'osx'))
File.write(File.join(tm, 'lib', 'escape.rb'), '')
File.write(File.join(tm, 'lib', 'osx', 'plist.rb'),
            "module OSX; module PropertyList; def self.load(io); {}; end; end; end\n")
ENV['TM_SUPPORT_PATH'] = tm

home = Dir.mktmpdir
FileUtils.mkdir_p(File.join(home, 'Library', 'Preferences'))
ENV['TM_APP_IDENTIFIER'] = 'test.todo.markers'
File.write(File.join(home, 'Library', 'Preferences', 'test.todo.markers.plist'), '')
ENV['HOME'] = home

require File.expand_path('../../lib/settings.rb', __FILE__)

failed = 0
check = lambda do |name, expected, actual|
  if expected == actual
    puts "PASS #{name}"
  else
    puts "FAIL #{name} -- want #{expected.inspect} got #{actual.inspect}"
    failed += 1
  end
end

task = Settings.markers.find { |m| m.name == 'TASK' }
check.call('TASK marker exists', true, !task.nil?)
if task
  show = lambda { |line| (m = line.match(task.regexp)) ? m[1] : nil }
  check.call('commented dash basic', 'Write the docs', show.call('# - [ ] Write the docs'))
  check.call('commented nested star', 'nested', show.call('#   * [ ] nested'))
  check.call('commented ordered item', 'ordered', show.call('# 1. [ ] ordered'))
  check.call('quoted', 'quoted', show.call('> - [ ] quoted'))
  check.call('double quoted', 'deep', show.call('>> - [ ] deep'))
  check.call('empty box rejected', nil, show.call('- [ ]'))
  check.call('bare TODO untouched', nil, show.call('TODO: not a checkbox'))
  check.call('code brackets rejected', nil, show.call('x = a[i]'))
  check.call('checked box rejected', nil, show.call('- [x] done already'))
  check.call('commented star', '"SOSimport", "SOSeffort"', show.call('# * [ ] "SOSimport", "SOSeffort"'))
  check.call('commented ordered', '"DweckWill"', show.call('# 1. [ ] "DweckWill"'))
  check.call('commented dash', '"SelfEfficacy", paste0("Efficacy", 1:8)', show.call('# - [ ] "SelfEfficacy", paste0("Efficacy", 1:8)'))
  check.call('commented bare box', 'fix it', show.call('# [] fix it'))
  check.call('R empty-index rejected', nil, show.call('x[] <- 1:3'))
end

# The TODO injection grammar highlights the checkbox marker itself as
# storage.type.class.todo, like the TODO keyword. Loads the real grammar.
require 'rexml/document'
tm_grammar = File.expand_path('../../Syntaxes/TODO.tmLanguage', File.dirname(__FILE__))
box_patterns = []
REXML::Document.new(File.read(tm_grammar)).elements.each('plist/dict/array/dict') do |d|
  d.elements.each('key') do |k|
    if k.text == 'match' && k.next_element && k.next_element.name == 'string'
      box_patterns << k.next_element.text
    end
  end
end
box = box_patterns.map { |pat| Regexp.new(pat) rescue nil }.compact.find do |re|
  '- [ ] x'.match?(re) && (m = '# [] y'.match(re)) && m[1] == '[]'
end
check.call('grammar has checkbox pattern', true, !box.nil?)
if box
  mark = lambda { |line| (m = line.match(box)) ? m[1] : nil }
  check.call('grammar: dash box', '- [ ]', mark.call('# - [ ] fix it'))
  check.call('grammar: bare box', '[]', mark.call('# [] fix it'))
  check.call('grammar: checked box', '- [x]', mark.call('# - [x] done'))
  check.call('grammar: index rejected', nil, mark.call('# see x[i] first'))
  check.call('grammar: star marker', '* [ ]', mark.call('# * [ ] label here'))
  check.call('grammar: ordered marker', '1. [ ]', mark.call('# 1. [ ] label here'))
end

puts "--- #{failed} failed ---"
exit(failed.zero? ? 0 : 1)
