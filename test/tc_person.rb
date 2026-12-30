require 'minitest/autorun'
require 'tempfile'
require_relative '../lib/cewebs-servicesbase/configuration'
require_relative '../lib/cewebs-servicesbase/person'

class TestPerson < Minitest::Test
  P = CEWebS::Person

  def persons(attributes,*roles)
    XML::Smart.string("<persons #{attributes}>#{roles.map { |r| "<person role='#{r}'/>" }.join}</persons>").find('/persons/person')
  end

  def test_role
    roles = ['admin','true','tutor','lecturer','limited','false','student','','Admin']
    assert_equal %w{true true limited limited false false false false false}, persons('limited="tutor, lecturer"',*roles).map { |p| P::role(p) }
    assert_equal %w{true true false false limited false false false false}, persons('',*roles).map { |p| P::role(p) }
    assert_equal %w{true true false false false false false false false}, persons('limited=""',*roles).map { |p| P::role(p) }
    assert_equal ['false'], XML::Smart.string('<persons><person/></persons>').find('/persons/person').map { |p| P::role(p) }
  end

  # older files: admin instead of role
  def test_role_admin
    doc = XML::Smart.string('<persons><person admin="true"/><person admin="limited"/><person admin="false"/><person role="false" admin="true"/></persons>')
    assert_equal %w{true limited false false}, doc.find('/persons/person').map { |p| P::role(p) }
  end

  def test_name
    { 'firstname="Jane" lastname="Doe"' => 'Jane Doe', 'firstname="" lastname="Doe"' => 'Doe', 'name="Jane Doe"' => 'Jane Doe', '' => '' }.each do |attributes,name|
      assert_equal name, P::name(XML::Smart.string("<person #{attributes}/>").root)
    end
  end

  # older files: the attribute does not exist, but can be set
  def test_missing_attributes
    Tempfile.create do |f|
      f.write '<persons><person id="a" name="Jane Doe" admin="true"/><person id="b" lastname="Old"/></persons>'
      f.close
      CEWebS::Configuration::apply(f.path,'valueReplace','/persons/./@limited','tutor')
      CEWebS::Configuration::apply(f.path,'valueReplace','/persons/person[@id="a"]/@lastname','Doe')
      CEWebS::Configuration::apply(f.path,'valueReplace','/persons/person[@id="b"]/@lastname','New')
      doc = XML::Smart.open(f.path)
      assert_equal 'tutor', doc.root.attributes['limited']
      assert_equal %w{Doe New}, doc.find('/persons/person').map { |p| p.attributes['lastname'] }
    end
  end
end
