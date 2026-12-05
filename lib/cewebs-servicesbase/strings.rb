# Please see the LICENSE.GPL file for copyright and distribution information
require 'xml/smart'
require 'redel'

module CEWebS
  # language aware and text finders for xml-smart
  module Find
    def lfind(what,language=['en']) #{{{
      (language || []).each do |l|
        [l,l.sub(/-.*/,'')].uniq.each do |e|
          next unless e =~ /\A[\w-]+\z/
          ret = find("#{what}[@xml:lang='#{e}']").first
          return ret if ret
        end
      end
      find(what).first
    end #}}}
    # text
    def sfind(what) #{{{
      find(what).first.to_s
    end #}}}
    # text in wiki syntax, converted to markup
    def sffind(what) #{{{
      node = find(what).first
      return '' if node.nil? || node.to_s == ''
      ReDel::Simple.parse(node.to_s).output(ReDel::HTML.new)
    end #}}}
  end
end

class XML::Smart::Dom
  include CEWebS::Find
end
class XML::Smart::Dom::Element
  include CEWebS::Find
end
