# Please see the LICENSE.GPL file for copyright and distribution information
require 'digest/md5'
require 'timeout'
require 'mimemagic'

module Didaktiki
  # what a request is about. All names are markup (A &amp; B), see Wiki::Encoding.
  class Context
    attr_reader :r, :custom, :persons, :access, :compartment

    def initialize(r) #{{{
      @r       = r
      @custom  = XML::Smart.open(file('custom.xml'))
      @persons = XML::Smart.open(file('persons.xml'))
      @compartment = name('c')
      @access  = Access.new(@custom,@persons,r.user,ReDel::XHTML::unweb(@compartment))
    end #}}}

    def file(name); CEWebS::data(@r.instance,name); end

    # names are part of links, so they are encoded
    def name(parameter); Wiki::Encoding::unescape(@r.raw(parameter).to_s.delete("\r\n")); end

    def what; @what ||= name('what') == '' ? 'Main' : name('what'); end
    def path; @compartment == '' ? CEWebS::data(@r.instance) : CEWebS::data(@r.instance,Wiki::Encoding::escape(@compartment)); end
    def storage(name=what); name == what ? (@storage ||= Wiki::Storage::Simple.new(path,name)) : Wiki::Storage::Simple.new(path,name); end
    def strings; @strings ||= XML::Smart.open(file('strings.xml')).lfind('/strings/strings',@r.language); end

    # parameter for links
    def cl; @compartment == '' ? '' : "&amp;CEWebS_c=#{Wiki::Encoding::escape(@compartment)}"; end
    def link(command,what=self.what,mode='document')
      "CEWebS://self/#{mode}/#{command}#{cl}" + (what ? "&amp;CEWebS_what=#{Wiki::Encoding::escape(what)}" : '')
    end

    def files(*more); more + %w{persons.xml strings.xml custom.xml}.map { |f| file(f) }; end

    def xhtml(text,storage=self.storage,rev=storage.current,discussion=false) #{{{
      output = Wiki::Parser::XHTML.new(storage,rev,strings,@persons,cl,discussion)
      [Timeout.timeout(10) { Wiki::Parser::Didaktiki.parse(text).prepare(output).output(output) },output]
    end #}}}
  end

  class Delivery < CEWebS::Delivery
    TYPES = { 'image' => :images, 'applet' => :applets, 'graph' => :graphs }

    def changes; %w{save ascurrent delete discuss image file}; end

    def prepare(r) #{{{
      c = Context.new(r)
      key = lambda { |*parts| Digest::MD5.hexdigest([r.command,*parts,c.compartment,r.language.join(',')].join('_')) }
      return CEWebS::Prepare.new(:cachekey => '', :authenticate => true) unless c.access.compartment?
      lock = !!(c.storage.get_meta('plock'))
      case r.command
        when 'show'
          CEWebS::Prepare.new(:cachekey => key.call(c.what,r.user), :authenticate => lock)
        when 'backlinks'
          CEWebS::Prepare.new(:cachekey => key.call(c.what), :authenticate => lock)
        when 'versions'
          CEWebS::Prepare.new(:cachekey => key.call(c.what,r.user), :authenticate => true)
        when 'pages'
          # the page it was opened from, for [back]
          CEWebS::Prepare.new(:cachekey => key.call(r.user,c.name('what')), :authenticate => true)
        when 'latex', 'html', 'edit', 'save', 'versionshow', 'diff', 'ascurrent', 'image', 'file', 'delete', 'discuss', 'exportwiki'
          CEWebS::Prepare.new(:cachekey => '', :authenticate => true)
        when 'aresource'
          CEWebS::Prepare.new(:cachekey => c.storage.get_object_id(c.name('file'),type(r),rev(c)).to_s, :authenticate => lock)
        when 'afile'
          CEWebS::Prepare.new(
            :cachekey => c.storage.get_object_id(c.name('file'),:files,rev(c)).to_s,
            :authenticate => lock || !!(c.storage.get_object_meta(c.name('file'),'lock',:files,rev(c)))
          )
        else unknown(r)
      end
    end #}}}

    def document(r) #{{{
      c = Context.new(r)
      return message(c,'accessdenied') unless readable?(c)
      view = View.new(c)
      case r.command
        when 'show';        show(c)
        when 'versionshow'; versionshow(c)
        when 'discuss';     discuss(c)
        when 'backlinks'
          modified = r.newer(*c.files(c.storage.cpath + 'revisions.xml',File.join(c.path,'linking.xml'))) or return nil
          CEWebS::Document.new(:content => view.render(:backlinks), :modified => modified)
        when 'pages'
          modified = r.newer(*c.files(File.join(c.path,'linking.xml'))) or return nil
          CEWebS::Document.new(:content => view.render(:pages), :modified => modified, :access => c.name('what') == '' ? [] : [back(c)])
        when 'versions'
          return message(c,'accessdenied') unless c.access.edit?
          modified = r.newer(*c.files(c.storage.cpath + 'revisions.xml')) or return nil
          CEWebS::Document.new(:content => view.render(:versions), :modified => modified, :access => [back(c)])
        when 'diff'
          return message(c,'accessdenied') unless c.access.edit?
          from, to = r['from'].to_i, r['to'].to_i
          return message(c,'diffsame') if from == to || c.storage.get_page(from).nil? || c.storage.get_page(to).nil?
          CEWebS::Document.new(
            :content => view.render([:diff,c.storage.get_diff(from,to)]),
            :access => [back(c)]
          )
        when 'delete'
          return message(c,'deleteforbidden') unless c.access.admin?
          c.storage.del_page
          redirect(c.link('pages',nil))
        when 'edit', 'save', 'ascurrent', 'image', 'file'
          c.access.edit? ? work(c) : message(c,'forbidden')
        else unknown(r)
      end
    end #}}}

    def file(r) #{{{
      c = Context.new(r)
      raise CEWebS::Error.new(c.strings.sfind('accessdenied'),403) unless readable?(c)
      case r.command
        when 'aresource'; object(c,type(r),'image/png')
        when 'afile';     object(c,:files)
        when 'html'
          CEWebS::File_.new(:content => Export::html(c), :name => 'export.html', :mime => 'text/html', :transform => true)
        when 'latex', 'exportwiki'
          raise CEWebS::Error.new(c.strings.sfind('accessdenied'),403) unless c.access.edit?
          CEWebS::File_.new(:content => Export::send(r.command,c), :name => r.command == 'latex' ? 'export.tgz' : 'Wiki.tgz', :mime => 'application/x-gtar')
        else unknown(r)
      end
    end #}}}

    private

    def type(r); TYPES[r.raw('type')] || :images; end
    def rev(c);  c.r.raw('rev').to_s == '' ? c.storage.current : c.r.raw('rev').to_i; end
    def back(c); { :href => c.link('show'), :text => c.strings.sfind('back') }; end
    def redirect(url); CEWebS::Document.new(:headers => [{ :name => 'Location', :value => url.gsub('&amp;','&') }]); end
    def message(c,name); CEWebS::Document.new(:content => View.new(c).render([:message,name])); end

    def readable?(c) #{{{
      c.access.compartment? && (%w{pages backlinks}.include?(c.r.command) || !c.storage.get_meta('alock') || c.access.edit?)
    end #}}}

    def object(c,type,mime=nil) #{{{
      name = c.name('file')
      obj  = c.storage.get_object(name,type,rev(c))
      raise CEWebS::Error.new('not found',404) if obj.nil? || obj.data.nil?
      return nil unless obj.modified > c.r.modified
      mime ||= (MimeMagic.by_path(ReDel::XHTML::unweb(name)) || MimeMagic.by_magic(obj.data) || 'application/octet-stream').to_s
      CEWebS::File_.new(:content => obj.data, :name => ReDel::XHTML::unweb(name), :mime => mime, :modified => obj.modified)
    end #}}}

    def show(c) #{{{
      s = c.storage
      modified = c.r.newer(*c.files(s.cpath + 'revisions.xml'))
      modified ||= Time.now if s.new?
      return nil if modified.nil?
      if s.new?
        text = "== #{c.what}\n#{c.strings.sfind('newpage')}"
        meta = {}
      else
        page = s.get_page
        text = page.data
        meta = page.meta
      end
      content = c.xhtml(text,s,s.current,meta['discussion'])[0]
      access = [{ :href => c.link('pages'), :text => c.strings.sfind('pages') }]
      access << { :href => c.link('versions'), :text => c.strings.sfind('versions') } unless s.new?
      access << { :href => c.link('edit'), :text => c.strings.sfind('edit') }
      CEWebS::Document.new(
        :content => View.new(c).render([:show,content,text,meta['conflict']]),
        :modified => modified,
        :access => access,
        :search => {
          :href => c.link('show').gsub('&amp;','&'),
          :description => [c.compartment,c.what].reject { |e| e == '' }.join(': '),
          :document => content
        }
      )
    end #}}}

    def versionshow(c) #{{{
      page = c.storage.get_page(rev(c)) or return message(c,'accessdenied')
      CEWebS::Document.new(
        :content => c.xhtml(page.data,c.storage,rev(c))[0],
        :access => [
          { :href => c.link('ascurrent') + "&amp;CEWebS_rev=#{rev(c)}", :text => c.strings.sfind('ascurrent'), :post => 'true' },
          { :href => c.link('show'), :text => c.strings.sfind('current') }
        ]
      )
    end #}}}

    def discuss(c) #{{{
      page    = c.storage.get_page
      comment = c.r['comment'].to_s.strip
      id      = c.r.raw('id').to_s
      if page && page.meta['discussion'] && comment != '' && id =~ /\A\d+\z/
        # positions are bytes, they are only known after the page has been created
        output = c.xhtml(page.data,c.storage,c.storage.current,true)[1]
        user   = c.access.name == '' ? c.r.user : c.access.name
        entry  = "'''#{user}, #{Time.now.strftime(c.strings.sfind('discussiondate'))}:''' #{comment}"
        text   = output.add_comment(page.data,id.to_i,entry)
        c.storage.add_page(text.sub(/\s*\z/,''),'','Comment added',page.meta,user) if text
      end
      redirect(c.link('show'))
    end #}}}

    def work(c) #{{{
      r = c.r
      s = c.storage
      case r.command
        when 'save'
          meta = %w{alock plock notexport discussion}.to_h { |m| [m,r.raw(m) == 'true'] }
          name = r['name'].to_s.strip
          return save(c,r['text'].to_s,r['eid'].to_s,'New Revision',meta,r.raw('rev').to_i,name == '' ? c.what : name)
        when 'ascurrent'
          page = s.get_page(rev(c)) or return message(c,'accessdenied')
          return save(c,page.data,'',"Promoted from #{rev(c)}",page.meta,s.current,c.what)
        when 'image'
          [:images_orig,:images].each { |t| s.del_object(c.name('del'),t) } if r.raw('del').to_s != ''
          add_image(c)
        when 'file'
          s.add_object_meta(c.name('meta'),{ 'lock' => r.raw('meta_lock') != 'false' },:files) if r.raw('meta').to_s != ''
          s.del_object(c.name('del'),:files) if r.raw('del').to_s != ''
          file = upload(c)
          s.add_object(file.value,file.data,{ 'lock' => r.raw('lock') != 'false' },:files) if file
      end
      # the page has to be created again, because it shows images
      FileUtils.touch(s.cpath + 'revisions.xml') if %w{image file}.include?(r.command) && !s.new?
      CEWebS::Document.new(
        :content => View.new(c).render([:edit,r['text'],{ 'image' => 'images', 'file' => 'files' }[r.command] || 'help']),
        :meta => [{ :httpequiv => 'expires', :content => '0' }],
        :access => [back(c)]
      )
    end #}}}

    def upload(c) #{{{
      file = c.r.parameter('file')
      file if file && file.raw.to_s != '' && file.data.to_s != ''
    end #}}}

    def add_image(c) #{{{
      file = upload(c) or return
      factor = 10 - c.r.raw('max').to_i.clamp(0,7)
      width, height = %w{maxwidth maxheight}.map { |m| c.custom.find("number(/custom/object/@#{m})").to_i }
      width = width * factor / 10
      # twice the pixels of the size it is shown at, so it is sharp on high resolution screens
      png = ReDel::Image::shrink(file.data,width * 2,height * 2) or return
      pw, ph = ReDel::Image::size(png)
      scale = [1.0, width.to_f / pw, height.to_f / ph].min
      c.storage.add_object(file.value,file.data,nil,:images_orig)
      c.storage.add_object(file.value,png,{ 'width' => (pw * scale).round, 'height' => (ph * scale).round },:images)
    end #}}}

    def save(c,text,eid,comment,meta,base,name) #{{{
      user = c.access.name == '' ? 'Unknown' : c.access.name
      c.storage.add_page(text.delete("\r").sub(/\s*\z/,''),eid,comment,meta.reject { |k,_| k == 'conflict' },user,base)
      what = name == c.what ? name : c.storage.move_page(name,user)
      redirect(c.link('show',what))
    end #}}}
  end
end
