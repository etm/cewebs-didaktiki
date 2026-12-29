# Please see the LICENSE.GPL file for copyright and distribution information
module Didaktiki
  # what new elements in the configuration look like
  class Elements < MarkUS
    template 'persons/person' do
      person_ :id => CEWebS::key[0..7], :role => 'false', :firstname => '', :lastname => '', :email => '', :pass => '', :group => '', :team => ''
    end
    template 'custom/exceptions/exception' do
      exception_
    end
    template 'custom/edit/person' do
      person_ :id => ''
    end
    template 'custom/compartments/compartment' do
      compartment_ :name => '', :type => 'private'
    end
    template 'custom/compartments/compartment/person' do
      person_ :id => ''
    end
    NAMES = ['persons/person','custom/exceptions/exception','custom/edit/person','custom/compartments/compartment','custom/compartments/compartment/person']
  end

  class Administration < CEWebS::Administration
    def dynamic(instance,part,path) #{{{
      if path == 'strings/strings'
        ele = XML::Smart.open_unprotected(CEWebS::data('Default','strings.xml')).find('/strings/strings').first
        ele.attributes['xml:lang'] = "xx-#{('a'..'z').to_a.sample(2).join}"
        ele.dump
      elsif Elements::NAMES.include?(path)
        Elements.new.xml_!(path)
      end
    end #}}}

    def entry_points(instance,language) #{{{
      strings = XML::Smart.open(CEWebS::data(instance,'strings.xml')).lfind('/strings/strings',language)
      point = lambda do |parameter,name,string|
        name = Wiki::Encoding::escape(name)
        { :command => 'show', :parameters => "CEWebS_#{parameter}=#{name}", :description => strings.sfind(string) % ReDel::XHTML::unweb(Wiki::Encoding::unescape(name)) }
      end
      custom = XML::Smart.open(CEWebS::data(instance,'custom.xml'))
      ret = custom.find('/custom/exceptions/exception').map { |e| point.call('what',e.to_s,'entrypoint_root') }
      ret += custom.find('/custom/compartments/compartment/@name').map { |e| point.call('c',e.to_s,'entrypoint_compartment') }
      linking = CEWebS::data(instance,'linking.xml')
      ret += XML::Smart.open(linking).find('/main/page/@name').map { |e| point.call('what',e.to_s,'entrypoint_page') } if File.exist?(linking)
      ret
    end #}}}
  end
end
