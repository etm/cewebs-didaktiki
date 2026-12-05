require 'minitest/autorun'
require_relative '../lib/cewebs-didaktiki/helpers/parser'

class TestHTML < Minitest::Test
  # knows one page
  class Storage
    Item = Struct.new(:data,:meta)
    attr_reader :links
    def name; 'Main'; end
    def subject; 'Main'; end
    def exist?(page); page == 'Known'; end
    def add_links(pages) @links = pages; end
    def update_references(_,cites) cites.to_h { |c| [c,'Books'] }; end
    def get_object(name,type,_) type == :images && name == 'a.png' ? Item.new('',{ 'width' => 10, 'height' => 20 }) : nil; end
    def get_object_id(name,type,rev) get_object(name,type,rev) && name; end
  end
  class Strings
    def sfind(what) what.capitalize; end
  end

  def page(text,discussion=false)
    @storage = Storage.new
    output = Wiki::Parser::XHTML.new(@storage,1,Strings.new,nil,'',discussion)
    Wiki::Parser::Didaktiki.parse(text).prepare(output).output(output)
  end

  def test_links
    out = page('[[Known]] [[Other|text]]')
    assert_includes out, '<a href="CEWebS://self/document/show&amp;CEWebS_what=Known">Known</a>'
    assert_includes out, '<a class="urgent" href="CEWebS://self/document/edit&amp;CEWebS_what=Other&amp;CEWebS_back=Main">text</a>'
    assert_equal %w{Known Other}, @storage.links
  end

  def test_table
    out = page("||hc2 Head ||\n||a || b ||\n[t1:Caption]\n\nsee [tab:t1]")
    assert_includes out, '<th colspan="2" class="margin-right-big margin-left-big">'
    assert_includes out, '<a id="table_1"></a>'
    assert_includes out, '[<a href="#table_1">1</a>]'
  end

  def test_media
    assert_includes page('[stream:http://a.b/c.mp4]'), '<video id="stream_0" height="406" width="720" controls="controls" src="http://a.b/c.mp4"></video>'
    out = page("[image:a.png|Text]\n[image:b.png]\n")
    assert_includes out, 'width="10" height="20" alt="Text"/>'
    assert_includes out, 'image-missing'
  end

  def test_discussion
    refute_includes page("* a\n"), 'discuss_0'
    assert_includes page("* a\n",true), 'discuss_0'
  end
end
