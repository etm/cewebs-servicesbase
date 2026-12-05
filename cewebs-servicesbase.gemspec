Gem::Specification.new do |s|
  s.name             = "cewebs-servicesbase"
  s.version          = "3.0.2"
  s.platform         = Gem::Platform::RUBY
  s.license          = "GPL-3.0-or-later"
  s.summary          = "Base for all services of CEWebS"

  s.description      = "Contracts (riddl) and code that is used by all services of CEWebS. Scaffolds new services."

  s.files            = Dir['{contracts/**/*,server/**/*,tools/**/*,lib/**/*}'] + %w(LICENSE.GPL Rakefile cewebs-servicesbase.gemspec README.md AUTHORS)
  s.require_path     = 'lib'
  s.extra_rdoc_files = ['README.md']
  s.bindir           = 'tools'
  s.executables      = ['cewebs-servicesbase']
  s.test_files       = Dir['test/tc_*.rb']

  s.required_ruby_version = '>=3.2'

  s.authors          = ['Juergen eTM Mangler']
  s.email            = 'juergen.mangler@gmail.com'
  s.homepage         = 'http://www.cewebs.org'

  s.add_runtime_dependency 'riddl', '~> 1.0'
  s.add_runtime_dependency 'thin', '~> 1.8'
  s.add_runtime_dependency 'markus', '~> 4.1'
  s.add_runtime_dependency 'xml-smart', '~> 0.5'
  s.add_runtime_dependency 'redel', '~> 3.1', '>= 3.1.3'
end
