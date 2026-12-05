require 'minitest/autorun'
require_relative '../lib/cewebs-servicesbase/configuration'

class TestConfiguration < Minitest::Test
  C = CEWebS::Configuration

  def test_names
    doc = XML::Smart.string('<a><b/></a>')
    ['Plain',"O'Neill",'Say "hi"','a [b','a ] b',%q{both " and '},'a/b|c','"',''].each do |name|
      doc.root.find('b').first.text = name
      path = "a/b[.=#{C::literal(name)}]"
      assert_equal 1, doc.find(path).length, name
      assert_equal 'a', C::parent(path), name
      assert_equal 'a/b', C::plain(path), name
      assert_equal path, C::parent(path + '/c'), name
    end
  end

  def test_parent
    assert_equal '/', C::parent('/a')
    assert_equal '.', C::parent('a')
    assert_equal 'a/x|a/y|a', C::parent('a/x|a/y|a/z')
    assert_equal 'a/b[c[@d="e/f"]]', C::parent('a/b[c[@d="e/f"]]/g')
  end

  def test_plain
    assert_equal 'a/z', C::plain('/a/x|/a[@b="c"]/z')
  end
end
