Gem::Specification.new do |s|
  s.name             = "cewebs-didaktiki"
  s.version          = "3.0.3"
  s.platform         = Gem::Platform::RUBY
  s.license          = "GPL-3.0-or-later"
  s.summary          = "Wiki for CEWebS"

  s.description      = "Pages that can be edited by everybody, with discussions and attached files."

  s.files            = Dir['{server/**/*,tools/**/*,lib/**/*}'] + %w(LICENSE.GPL Rakefile cewebs-didaktiki.gemspec README.md AUTHORS)
  s.require_path     = 'lib'
  s.extra_rdoc_files = ['README.md']
  s.bindir           = 'tools'
  s.executables      = ['cewebs-didaktiki']
  s.test_files       = Dir['test/tc_*.rb']

  s.required_ruby_version = '>=3.2'

  s.authors          = ['Juergen eTM Mangler']
  s.email            = 'juergen.mangler@gmail.com'
  s.homepage         = 'http://www.cewebs.org'

  s.add_runtime_dependency 'cewebs-servicesbase', '~> 3.0', '>= 3.0.2'
  s.add_runtime_dependency 'diff-lcs', '~> 1.6'
  s.add_runtime_dependency 'mimemagic', '~> 0.4'
end
