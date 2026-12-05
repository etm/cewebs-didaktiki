require 'minitest/autorun'
require 'timeout'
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

  def test_unfinished_columns
    out = Timeout.timeout(5) { page("a\n\n@@@\n== B\nc") }
    assert_includes out, '@@@'
    assert_includes out, 'B</h1>'
  end

  def test_separator_in_column
    out = Timeout.timeout(5) { page("@@@\n== A\nx\n----\ny\n@@@---\n== B\nz\n@@@\n") }
    assert_equal 2, out.scan('class="column"').length
  end

  def test_empty_link
    assert_includes page('a [[]] b'), '[[]]'
    assert_equal 'a [[]] [[New]]', Wiki::Parser::PRename.parse('a [[]] [[Old]]').output(Wiki::Parser::ORename.new(nil,'Old','New'))
  end

  def test_link_with_brackets
    assert_includes page('[http://a.b/c|d [e] f] g'), '<a href="http://a.b/c">d [e] f</a>'
  end

  def comment(text,id)
    output = Wiki::Parser::XHTML.new(Storage.new,1,Strings.new,nil,'',true)
    Wiki::Parser::Didaktiki.parse(text).prepare(output).output(output)
    output.add_comment(text,id,'NEW')
  end

  def test_add_comment
    assert_equal "* ü\n* b\n\nNEW\n\nc", comment("* ü\n* b\n\nc",0)
    assert_equal "* a\n* b\n\nNEW\n\n", comment("* a\n* b",0)
    assert_equal "; T:   * a\n* b\n\nNEW\n\nc", comment("; T:   * a\n* b\n\nc",0)
    assert_equal "@@@\n== A\n* a\n\nNEW\n\n@@@---\n== B\nb\n@@@\n", comment("@@@\n== A\n* a\n\n@@@---\n== B\nb\n@@@\n",0)
    assert_equal "@@@\n* a\n\nNEW\n\n@@@\n", comment("@@@\n* a \n@@@\n",0)
    assert_nil comment('* a',5)
  end

  def test_discussion
    refute_includes page("* a\n"), 'discuss_0'
    assert_includes page("* a\n",true), 'discuss_0'
  end
end
