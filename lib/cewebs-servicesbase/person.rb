# Please see the LICENSE.GPL file for copyright and distribution information
require 'xml/smart'

module CEWebS
  # The users in the persons.xml
  #
  #   <persons limited="tutor lecturer">
  #     <person id="" firstname="" lastname="" email="" pass="" role="" group="" team=""/>
  #   </persons>
  module Person
    # older files have one attribute name
    def self::name(person) #{{{
      name = %w{firstname lastname}.map { |a| person.attributes[a].to_s.strip }.reject(&:empty?).join(' ')
      name == '' ? person.attributes['name'].to_s : name
    end #}}}

    # The attribute role is an arbitrary word, this is what it means: 'true' for admin (and true, from
    # older files), 'limited' for all words in the attribute limited of persons, 'false' for everything
    # else. In older files the attribute is called admin
    def self::role(person) #{{{
      role = (person.attributes['role'] || person.attributes['admin']).to_s.strip
      if %w{admin true}.include?(role)
        'true'
      elsif (person.parent.attributes['limited'] || 'limited').split(/[\s,]+/).include?(role)
        'limited'
      else
        'false'
      end
    end #}}}
    def self::admin?(person); role(person) == 'true'; end
  end
end
