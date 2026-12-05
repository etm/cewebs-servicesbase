# Please see the LICENSE.GPL file for copyright and distribution information
require 'redel'

module CEWebS
  # Base for everything that produces markup.
  #
  # Subclasses implement plain methods that use the markus syntax (div_ ...) and
  # are rendered with
  #
  #   SomeView.new(...).render(:document)
  #
  # See MarkUS for further methods (text_, space_, javascript_, style_, capture_!, h_!).
  class View < MarkUS

    def self::inherited(subclass) #{{{
      super
      subclass.template :view do
        @__calls.each { |c| send(*c) }
        nil
      end
    end #}}}

    def render(*calls) #{{{
      html_! :view, :__calls => calls
    end #}}}

    def a_peg_(content,attrs={}) #{{{
      text_ '['
      a_ content, attrs
      text_ ']'
    end #}}}

    def small_img_(name,attrs={}) #{{{
      attrs = {:alt => ''}.merge(attrs)
      attrs = {:title => attrs[:alt]}.merge(attrs)
      img_ attrs.merge(
        :class => ['small align-top',attrs[:class]].compact.join(' '),
        :src => "CEWebS://small/icon/#{name}",
        :width => '16',
        :height => '16'
      )
    end #}}}

    def date_(name,p={}) #{{{
      p = {:value => Time.now.strftime('%Y-%m-%d')}.merge(p.compact)
      span_ :class => 'margin-right-big' do
        input_ :id => name, :name => name, :value => p[:value], :type => 'date'
      end
    end #}}}

    def time_(name,p={}) #{{{
      p = {:hour => Time.now.hour, :minute => Time.now.min}.merge(p.compact)
      span_ :class => 'margin-right-big' do
        [['hour','00'..'23'],['minute','00'..'59']].each do |part,range|
          select_ :name => "#{name}_#{part}" do
            range.each do |n|
              option_ n, :selected => (n.to_i == p[part.to_sym].to_i ? 'selected' : nil)
            end
          end
        end
      end
    end #}}}

    # url for links between services, resolved by the engine
    def self::link(mode,command,parameters={},amp='&amp;',target='self') #{{{
      "CEWebS://#{target}/#{mode}/#{command}" + parameters.reject{ |_,v| v.nil? || v == '' }.map { |k,v|
        "#{amp}CEWebS_#{k}=#{URI.encode_www_form_component(v.to_s)}"
      }.join
    end #}}}
    def link(*args); View::link(*args); end
  end
end
