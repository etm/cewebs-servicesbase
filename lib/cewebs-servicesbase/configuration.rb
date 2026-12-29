# Please see the LICENSE.GPL file for copyright and distribution information
require 'xml/smart'

module CEWebS
  # Changes in configuration files. The same operation is applied by the AMan (to
  # its copy), by the services, and by the engine.
  module Configuration
    # condition in a path, the texts in it can contain everything
    PREDICATE = /(?<predicate>\[(?:[^\[\]"']|"[^"]*"|'[^']*'|\g<predicate>)*\])/

    # text in a condition
    def self::literal(text) #{{{
      return "\"#{text}\"" unless text.include?('"')
      return "'#{text}'" unless text.include?("'")
      'concat(' + text.split(/(")/).reject(&:empty?).map { |t| t == '"' ? %q{'"'} : "\"#{t}\"" }.join(',') + ')'
    end #}}}

    # path without conditions: a/b[@id="x"]/c => a/b/c
    # If there are multiple paths (connected by |) the last one is the actual path.
    def self::plain(path) #{{{
      path.gsub(PREDICATE,'').split('|').last.to_s.sub(/\A\/+/,'')
    end #}}}

    def self::apply(file,operation,path,xml='') #{{{
      node = nil
      if %w{treeAdd treeAddDynamic treeReplace}.include?(operation)
        raise 'The piece of xml you return is empty!' if xml.to_s.strip == ''
        node = XML::Smart.string(xml).root
      end
      XML::Smart.modify(file) do |doc|
        case operation
          when 'treeDelete', 'valueDelete'
            doc.find("(#{path})[1]").delete_all!
          when 'treeAdd', 'treeAddDynamic'
            # the path selects all elements the new one can be placed after
            pos = doc.find(path).last
            if pos
              pos.add_after node
            else
              parent = parent(path)
              first = doc.find(parent + '/*').first
              first ? first.add_before(node) : doc.find(parent).first.add(node)
            end
          when 'treeReplace'
            old = doc.find(path).first
            if old
              old.replace_by node
            else
              doc.find(parent(path)).first.add node
            end
          when 'valueAdd'
            name = path[/[^\/]+\z/]
            doc.find(parent(path)).each do |ele|
              if name[0] == '@'
                ele.attributes[name[1..-1]] = xml
              else
                ele.add(name,xml)
              end
            end
          when 'valueReplace'
            nodes = doc.find(path)
            nodes.each do |ele|
              ele.is_a?(XML::Smart::Dom::Attribute) ? ele.value = xml : ele.text = xml
            end
            # attributes that are missing in older files
            name = path[/\/@([^\/]+)\z/,1]
            doc.find(parent(path)).each { |ele| ele.attributes[name] = xml } if name && nodes.empty?
          else
            raise "Operation #{operation} not known!"
        end
      end
    end #}}}

    # new order for the children of path, returns the resulting xml
    def self::sort(file,path,order) #{{{
      ret = nil
      XML::Smart.modify(file) do |doc|
        doc.find(path).each do |p|
          order.each do |o|
            p.find('.' + o).each do |ele|
              ele.parent.add(ele)
              ret = p
            end
          end
          ret = ret.dump if ret
        end
      end
      ret
    end #}}}

    # everything up to the last / outside of conditions
    def self::parent(path) #{{{
      i = path.gsub(PREDICATE) { |m| ' ' * m.length }.rindex('/') or return '.'
      i == 0 ? '/' : path[0...i]
    end #}}}
  end
end
