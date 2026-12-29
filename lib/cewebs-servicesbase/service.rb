# Please see the LICENSE.GPL file for copyright and distribution information
require 'thin'
require 'time'
require 'cgi'
require 'uri'
require 'fileutils'
require 'securerandom'
require 'riddl/server'
require 'riddl/client'
require 'xml/smart'
require 'redel'
require_relative 'view'
require_relative 'strings'
require_relative 'configuration'
require_relative 'password'
require_relative 'person'

# Services call each other while they are answering a request (engine -> aman ->
# engine), so a request must never block the whole server.
module CEWebS
  module Threaded
    def threaded?; true; end
  end
end
Thin::Connection.prepend CEWebS::Threaded

module CEWebS
  CONTRACTS = File.expand_path(File.join(__dir__,'..','..','contracts'))

  # Declaration of a service. It includes the contracts of this gem with contracts/{name}.xml,
  # everything else is relative to the file.
  def self::declaration(file) #{{{
    doc = XML::Smart.string(File.read(file))
    doc.register_namespace 'xi', 'http://www.w3.org/2001/XInclude'
    doc.find('//xi:include/@href').each do |h|
      h.value = h.value.start_with?('contracts/') ? File.join(CONTRACTS,File.basename(h.value)) : File.expand_path(h.value,File.dirname(file))
    end
    doc
  end #}}}

  class << self
    attr_reader :data_dir
    # contains keys and users, so it is not for other users of the server
    def data_dir=(dir)
      File.chmod(0700,dir)
      @data_dir = dir
    end
    def data(*path); File.join(data_dir,*path.map(&:to_s)); end
    def key; SecureRandom.hex(16); end
    def key?(key); key.to_s =~ /\A\h{32}\z/ ? true : false; end
  end

  class Error < StandardError
    attr_reader :status
    def initialize(message='not possible',status=400)
      super(message)
      @status = status
    end
  end

  ### messages

  # value is safe to be used in markup (and in attributes with double quotes), raw
  # is what the user typed. ' is kept, because it is part of the wiki syntax.
  Parameter = Struct.new(:name,:raw,:data) do
    def value; raw.to_s.gsub(/[&<>"]/,'&' => '&amp;','<' => '&lt;','>' => '&gt;','"' => '&quot;'); end
  end

  Document = Struct.new(:content,:modified,:js,:headers,:links,:meta,:access,:breadcrumbs,:search,:keyword_init => true)
  File_    = Struct.new(:content,:name,:mime,:modified,:transform,:keyword_init => true)
  Prepare  = Struct.new(:cachekey,:authenticate,:keyword_init => true)

  # the lists of a Document consist of hashes
  LISTS = [:headers,:links,:meta,:access,:breadcrumbs]

  class Messages < MarkUS
    template :prepare do
      prepare_ do
        cachekey_ @data.cachekey.to_s
        authenticate_ @data.authenticate ? 'true' : 'false'
      end
    end
    template :document do
      document_ do
        content_ @data.content.to_s
        modified_ @data.modified.iso8601(6) if @data.modified
        # library the content needs, only jquery is available
        js_ @data.js.to_s
        LISTS.each do |l|
          (@data[l] || []).each { |e| template_! :fields, l, e }
        end
        template_! :fields, :search, @data.search if @data.search
        nil
      end
    end
    # list of hashes
    template :list do
      list_ do
        @data.each { |e| template_! :fields, :item, e }
        nil
      end
    end
    template :fields do |name,fields|
      element_! name.to_s do
        fields.each { |k,v| element_! k.to_s, v.to_s unless v.nil? }
        nil
      end
    end

    def self::create(template,data)
      new.xml_!(template,:data => data)
    end

    def self::fields(node)
      node.find('*').to_h { |e| [e.qname.name.to_sym,e.to_s] }
    end
    def self::parse_list(xml)
      XML::Smart.string(xml).find('/list/item').map { |e| fields(e) }
    end
    def self::parse_prepare(xml)
      f = fields(XML::Smart.string(xml).root)
      Prepare.new(:cachekey => f[:cachekey].to_s, :authenticate => f[:authenticate] == 'true')
    end
    def self::parse_document(xml)
      root = XML::Smart.string(xml).root
      ret = Document.new(
        :content => root.sfind('content'),
        :modified => (Time.iso8601(root.sfind('modified')) rescue nil),
        :js => root.sfind('js')
      )
      LISTS.each { |l| ret[l] = root.find(l.to_s).map { |e| fields(e) } }
      search = root.find('search').first
      ret.search = fields(search) if search
      ret
    end
  end

  ### client

  class Remote
    class Unavailable < Error; end

    # posted: the user has sent a form, and not just opened a link
    def initialize(url,key,user: nil,language: nil,posted: false)
      @url = url.to_s.sub(/\/+\z/,'')
      @headers = { 'CEWEBS-KEY' => key, 'CEWEBS-USER' => user, 'CEWEBS-LANGUAGE' => language && language.join(','), 'CEWEBS-POSTED' => posted ? 'true' : nil }
    end

    # returns status, body, headers. 304 is not an error
    def call(method,path='',parameters=[],headers={}) #{{{
      paras = parameters.map { |p| p.is_a?(::Array) ? Riddl::Parameter::Simple.new(p[0].to_s,p[1].to_s) : p }
      paras += @headers.merge(headers).reject { |_,v| v.nil? || v.to_s == '' }.map { |k,v| Riddl::Header.new(k,v.to_s) }
      status, response, rheaders = Riddl::Client.new(@url).resource(path).request(method => paras)
      body = response && response[0] ? response[0].value : ''
      body = body.read if body.respond_to?(:read)
      body = body.to_s
      raise Unavailable.new("#{@url} not reachable",502) if status == 0
      raise Error.new(body == '' ? "#{@url} returned #{status}" : body.dup.force_encoding('UTF-8'),status) unless status == 304 || (200..299).include?(status)
      [status,body,rheaders]
    end #}}}

    def list(path,parameters=[]); Messages::parse_list(call(:get,path,parameters)[1]); end
  end

  ### requests

  class Request
    attr_reader :instance, :command, :key, :user, :language, :modified, :parameters

    def initialize(h,p,instance,command) #{{{
      @instance = instance
      @command  = command
      @key      = h['CEWEBS_KEY'].to_s
      @user     = h['CEWEBS_USER'].to_s
      @language = h['CEWEBS_LANGUAGE'].to_s.split(',')
      @posted   = h['CEWEBS_POSTED'] == 'true'
      @modified = Time.iso8601(h['CEWEBS_MODIFIED'].to_s) rescue Time.at(0)
      @parameters = p.map do |e|
        if e.is_a?(Riddl::Parameter::Complex)
          data = e.value.respond_to?(:read) ? e.value.read : e.value
          Parameter.new(e.name,e.filename.to_s.dup.force_encoding('UTF-8'),data)
        else
          Parameter.new(e.name,e.value.to_s.dup.force_encoding('UTF-8').scrub)
        end
      end
    end #}}}

    def posted?; @posted; end
    def parameter(name); @parameters.reverse.find { |p| p.name == name }; end
    # safe for markup
    def [](name); (p = parameter(name)) && p.value; end
    def raw(name); (p = parameter(name)) && p.raw; end
    def decode(name); (v = raw(name)) && v.unpack1('m').force_encoding('UTF-8'); end

    # newest modification, nil if the engine already has a current copy
    def newer(*files) #{{{
      newest = files.select { |f| File.exist?(f) }.map { |f| File.mtime(f) }.max || Time.now
      newest.floor(6) > @modified ? newest : nil
    end #}}}
  end

  module Respond
    def respond #{{{
      yield
    rescue Error => e
      @status = e.status
      Riddl::Parameter::Complex.new('error','text/plain',e.message)
    rescue => e
      puts e.full_message
      @status = 500
      Riddl::Parameter::Complex.new('error','text/plain',e.message)
    end #}}}
    def xml(template,data)
      Riddl::Parameter::Complex.new('result','text/xml',Messages::create(template,data))
    end
  end

  ### delivery

  # Subclasses implement prepare, document, file and chunk. All get a Request.
  # document and file return nil if the copy of the engine is current.
  class Delivery
    def authorized?(r)
      r.instance =~ /\A\d+\z/ && CEWebS::key?(r.key) && File.exist?(CEWebS::data(r.instance,"key:#{r.key}"))
    end
    # Commands that change something. They need a form, or a link with the attribute
    # data-post (post in the access list). Otherwise links of others could change something.
    def changes; []; end
    def prepare(r);  unknown(r); end
    def document(r); unknown(r); end
    def file(r);     unknown(r); end
    def chunk(r);    unknown(r); end
    def unknown(r); raise Error.new("Command #{CGI.escapeHTML(r.command)} not found!",404); end
  end

  class DoDelivery < Riddl::Implementation #{{{
    include Respond
    def response
      respond do
        service, mode = @a
        r = Request.new(@h,@p,@r[0],@r[2])
        raise Error.new('not allowed',403) unless service.authorized?(r)
        raise Error.new('not possible with a link',405) if service.changes.include?(r.command) && !r.posted?
        ret = service.send(mode,r)
        if ret.nil?
          @status = 304
          next []
        end
        case ret
          when Prepare;  xml(:prepare,ret)
          when Document; xml(:document,ret)
          when File_
            @headers << Riddl::Header.new('CEWEBS-NAME',URI.encode_www_form_component(ret.name)) if ret.name
            @headers << Riddl::Header.new('CEWEBS-MODIFIED',ret.modified.iso8601(6)) if ret.modified
            @headers << Riddl::Header.new('CEWEBS-TRANSFORM','true') if ret.transform
            Riddl::Parameter::Complex.new('result',ret.mime,ret.content.to_s)
        end
      end
    end
  end #}}}

  def self::delivery(service) #{{{
    Proc.new do
      on resource do
        %w{prepare document file chunk}.each do |mode|
          on resource mode do
            on resource do
              run DoDelivery, service, mode if get 'command'
              run DoDelivery, service, mode if post 'command'
            end
          end
        end
      end
    end
  end #}}}

  ### administration

  # Subclasses implement dynamic (new elements) and entry_points.
  class Administration
    def authorized?(instance,key)
      instance =~ /\A\d+\z/ && CEWebS::key?(key) && File.exist?(CEWebS::data(instance,"key:#{key}"))
    end
    def directory(instance); CEWebS::data(instance); end

    # what a new element looks like
    def dynamic(instance,part,path); nil; end
    def entry_points(instance,language); []; end

    def create(authentication,key,description) #{{{
      raise Error.new('invalid key',403) unless CEWebS::key?(key)
      repo = XML::Smart.open(CEWebS::data('repositories.xml')).find('/repositories/repository').find { |r| r.sfind('key') == authentication }
      raise Error.new('repository not known',403) if repo.nil? || authentication == ''
      instance = nil
      XML::Smart.modify(CEWebS::data('descriptions.xml'),'<descriptions/>') do |doc|
        instance = (1..).find { |i| !File.exist?(CEWebS::data(i)) }
        doc.root.add('instance',{ 'id' => instance, 'repository' => repo.attributes['id'] },description)
        FileUtils.cp_r(CEWebS::data('Default'),CEWebS::data(instance),:preserve => true)
        FileUtils.touch(CEWebS::data(instance,"key:#{key}"))
      end
      instance
    end #}}}

    def delete(instance) #{{{
      FileUtils.rm_r(CEWebS::data(instance))
      XML::Smart.modify(CEWebS::data('descriptions.xml'),'<descriptions/>') do |doc|
        doc.find("/descriptions/instance[@id='#{instance}']").delete_all!
      end
    end #}}}

    def parts(instance) #{{{
      dir = directory(instance)
      XML::Smart.open(File.join(dir,'aman.xml')).find('/parts/part').map do |e|
        {
          :identifier => e.attributes['id'],
          :share => e.attributes['share'],
          :schema => File.read(File.join(dir,e.attributes['schema'])),
          :xml => File.read(File.join(dir,e.sfind('xml'))),
          :description => e.find('description').map(&:dump).join
        }
      end
    end #}}}

    # returns the xml that has been used
    def change(instance,part,operation,path,xml) #{{{
      dir = directory(instance)
      node = XML::Smart.open(File.join(dir,'aman.xml')).find('/parts/part').find { |e| e.attributes['id'] == part }
      raise Error.new('part not known',404) if node.nil?
      if operation == 'treeAddDynamic'
        # without conditions, and without positions before |
        xml = dynamic(instance,part,Configuration::plain(path)) || xml
      end
      Configuration::apply(File.join(dir,node.sfind('xml')),operation,path,xml)
      xml
    end #}}}
  end

  class DoAdministration < Riddl::Implementation #{{{
    include Respond
    def response
      respond do
        admin, operation = @a
        if operation != :create
          raise Error.new('not allowed',403) unless admin.authorized?(@r[0],@h['CEWEBS_KEY'].to_s)
        end
        case operation
          when :create
            xml :list, [{ :instance => admin.create(@p[0].value,@p[1].value,@p[2].value) }]
          when :delete
            admin.delete(@r[0])
            []
          when :parts
            xml :list, admin.parts(@r[0])
          when :change
            xml :list, [{ :xml => admin.change(@r[0],@r[2],*@p.map { |e| e.value.to_s.dup.force_encoding('UTF-8') }) }]
          when :entrypoints
            xml :list, admin.entry_points(@r[0],@h['CEWEBS_LANGUAGE'].to_s.split(','))
        end
      end
    end
  end #}}}

  def self::administration(admin) #{{{
    Proc.new do
      run DoAdministration, admin, :create if post 'create'
      on resource do
        run DoAdministration, admin, :delete if delete 'key'
        on resource 'parts' do
          run DoAdministration, admin, :parts if get 'key'
          on resource do
            run DoAdministration, admin, :change if put 'change'
          end
        end
        on resource 'entrypoints' do
          run DoAdministration, admin, :entrypoints if get 'key'
        end
      end
    end
  end #}}}
end
