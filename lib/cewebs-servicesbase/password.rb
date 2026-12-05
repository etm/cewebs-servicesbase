# Please see the LICENSE.GPL file for copyright and distribution information
require 'digest/sha2'
require 'openssl'
require 'securerandom'
require 'xml/smart'

module CEWebS
  # The attribute pass in the persons.xml: scrypt${salt}${hash}
  module Password
    HASHED = /\Ascrypt\$(\h{32})\$\h{64}\z/

    def self::create(text,salt=SecureRandom.hex(16)) #{{{
      hash = OpenSSL::KDF.scrypt(text.to_s,:salt => salt,:N => 2**14,:r => 8,:p => 5,:length => 32)
      "scrypt$#{salt}$#{hash.unpack1('H*')}"
    end #}}}

    def self::hashed?(stored); stored.to_s.match?(HASHED); end

    # passwords that have been written into the file by hand are not hashed
    def self::valid?(stored,text) #{{{
      given = create(text,*stored.to_s[HASHED,1])
      return false if stored.to_s == ''
      given = text.to_s unless hashed?(stored)
      OpenSSL.fixed_length_secure_compare(Digest::SHA256.digest(stored),Digest::SHA256.digest(given))
    end #}}}

    # xml of a change (see Configuration) without readable passwords
    def self::protect(operation,path,xml) #{{{
      return xml if xml.to_s.strip == ''
      if operation.start_with?('value')
        path.end_with?('@pass') && !hashed?(xml) ? create(xml) : xml
      else
        doc = XML::Smart.string(xml)
        doc.find('//@pass').each { |a| a.value = create(a.value) unless a.value == '' || hashed?(a.value) }
        doc.root.dump
      end
    end #}}}
  end
end
