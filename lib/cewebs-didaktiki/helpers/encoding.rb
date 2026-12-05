# Please see the LICENSE.GPL file for copyright and distribution information
require 'redel'

module Wiki
  # names of pages and files <=> names usable in urls and in the file system
  module Encoding
    CHARS  = /[^\-_.!~*'()a-zA-Z\d;:@=$,\[\]]/.freeze
    LCHARS = /[^\-_.!~*'()a-zA-Z\d;@=$,\[\]]/.freeze

    def self::escape(string)
      ret = ReDel::XHTML::unweb(string.to_s).gsub(CHARS) { |a| "~#{a.ord}~" }
      # . and .. are directories
      ret =~ /\A\.+\z/ ? ret.gsub('.','~46~') : ret
    end
    def self::latex(string)
      ReDel::XHTML::unweb(string.to_s).gsub(LCHARS) { |a| "+#{a.ord}+" }
    end

    # returns markup
    def self::unescape(string)
      ReDel::XHTML::web(string.to_s.gsub(/~(\d+)~/) { [$1.to_i].pack('U') })
    end
  end
end
