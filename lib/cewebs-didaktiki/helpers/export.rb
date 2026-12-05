# Please see the LICENSE.GPL file for copyright and distribution information
require 'tmpdir'
require 'open3'

module Didaktiki
  module Export
    # storage and page for everything that may be exported
    def self::pages(c,names) #{{{
      names.filter_map do |n|
        storage = c.storage(n)
        page = storage.get_page
        [storage,page] if page && !page.meta['notexport'] && (!page.meta['alock'] || c.access.edit?)
      end
    end #}}}
    def self::selected(c)
      c.r.parameter('asindex') ? c.storage.get_links : [c.what]
    end

    def self::archive #{{{
      Dir.mktmpdir do |dir|
        yield dir
        Open3.capture2('tar','-C',dir,'-czf','-','.',:binmode => true)[0]
      end
    end #}}}

    def self::html(c) #{{{
      names = selected(c)
      names = names.sort if c.r.parameter('sort')
      content = pages(c,names).map { |storage,page| c.xhtml(page.data,storage)[0].strip }.join
      View.new(c).render([:export,c.name('style'),content])
    end #}}}

    def self::latex(c) #{{{
      width = c.custom.find('number(/custom/object/@maxwidth)').to_i
      cites, refs, inputs = [], [], +''
      archive do |dir|
        pages(c,selected(c)).each do |storage,page|
          name = Wiki::Encoding::latex(storage.name).gsub('/','+47+')
          inputs << "\\input{#{name}.tex}\n"
          latex = Wiki::Parser::LaTeX.new(storage,storage.current,c.strings,width,cites,refs)
          File.write(File.join(dir,"#{name}.tex"),Wiki::Parser::Didaktiki.parse(page.data).prepare(latex).output(latex).strip)
          objects(dir,'Images',storage,:images_orig)
        end
        used = refs.select { |name,_| cites.include?(name) }.each_with_index.map { |(_,text),i| text.sub('xxx',(i+1).to_s) }
        bib = used.empty? ? '' : "\\begin{thebibliography}{}\n  #{used.join("\n  ")}\n\\end{thebibliography}\n"
        File.write(File.join(dir,'__references.tex'),bib)
        File.write(File.join(dir,'__list_of_exported_pages.tex'),inputs)
      end
    end #}}}

    def self::exportwiki(c) #{{{
      names = XML::Smart.open(File.join(c.path,'linking.xml')).find('/main/page/@name').map { |n| Wiki::Encoding::unescape(n.to_s) }
      archive do |dir|
        pages(c,names).each do |storage,page|
          data = File.join(dir,'Data',storage.subject)
          FileUtils.mkdir_p(data)
          File.write(File.join(data,'markup'),page.data)
          File.write(File.join(data,'meta'),page.meta.map { |k,v| "#{k}: #{v}\n" }.join)
          objects(dir,'Images',storage,:images)
          objects(dir,'Files',storage,:files)
        end
      end
    end #}}}

    def self::objects(dir,target,storage,type) #{{{
      storage.get_object_list(type).each do |obj|
        path = File.join(dir,target,storage.subject)
        FileUtils.mkdir_p(path)
        File.binwrite(File.join(path,obj.data),storage.get_object(Wiki::Encoding::unescape(obj.data),type).data)
      end
    end #}}}
  end
end
