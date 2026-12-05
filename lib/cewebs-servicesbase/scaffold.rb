# Please see the LICENSE.GPL file for copyright and distribution information
require 'fileutils'

module CEWebS
  # Used by the tools of all gems
  module Scaffold
    # Copies everything in template, and further files, to dir. If dir already exists
    # its data and configuration is kept, everything else is updated.
    def self::create(template,dir,*files) #{{{
      update = File.exist?(dir)
      FileUtils.mkdir_p(dir)
      sources = Dir.glob(File.join(template,'*')) + files
      sources.reject! { |f| File.basename(f) == 'data' || f.end_with?('.conf') } if update
      FileUtils.cp_r(sources,dir,:remove_destination => true)
      # contains keys and users
      File.chmod(0700,File.join(dir,'data')) if File.directory?(File.join(dir,'data'))
      puts 'Directory already exists, updating ...' if update
      !update
    end #}}}

    # data of a scaffolded service
    def self::data(dir,*path) #{{{
      file = File.join(File.expand_path(dir),'data',*path)
      File.exist?(file) ? file : abort("#{file} not found")
    end #}}}
  end
end
