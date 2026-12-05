# Please see the LICENSE.GPL file for copyright and distribution information
require 'cewebs-servicesbase/service'
require_relative 'helpers/wiki_storage'
require_relative 'helpers/access'
require_relative 'helpers/views'
require_relative 'helpers/export'
require_relative 'delivery'
require_relative 'administration'

module Didaktiki
  SERVER = CEWebS::declaration(File.join(__dir__,'implementation.xml'))

  def self::implementation(opts) #{{{
    CEWebS::data_dir = File.expand_path(opts[:data_dir] || 'data',opts[:basepath])

    Proc.new do
      interface 'delivery', &CEWebS::delivery(Didaktiki::Delivery.new)
      interface 'administration', &CEWebS::administration(Didaktiki::Administration.new)
    end
  end #}}}
end
