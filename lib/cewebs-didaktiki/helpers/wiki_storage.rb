# Please see the LICENSE.GPL file for copyright and distribution information
require 'time'
require 'digest/md5'
require 'fileutils'
require 'open3'
require 'tmpdir'
require 'diff/lcs'
require 'xml/smart'
require_relative 'parser'

module Wiki
  module Storage
    StorageObject  = Struct.new(:data,:meta,:modified)
    RevisionObject = Struct.new(:rev,:modified,:user,:comment,:action)

    # Same layout on disk as before:
    #   linking.xml, references.xml, Data/{page}/{revision}, Data/{page}/revisions.xml
    #   Data/{page}/{images|files|applets|graphs}/{name}/{revision}
    class Simple
      attr_reader :path, :current, :subject, :name, :cpath

      def self::words(text)
        text.scan(/[^.,()='"\[\]:;!?{}&\t\n\r ]+|[.,()='"\[\]:;!?{}&\t\n\r ]/)
      end

      def initialize(path,subject) #{{{
        @path    = path.to_s
        FileUtils.mkdir_p(File.join(@path,'Data'))
        File.write(linking,'<main/>') unless File.exist?(linking)

        @name    = subject.to_s
        @subject = Wiki::Encoding::escape(@name)
        @cpath   = File.join(@path,'Data',@subject) + '/'
        @current = File.exist?(revisions) ? XML::Smart.open(revisions).find('count(/revisions/revision)').to_i : 0
      end #}}}

      def new?; @current == 0; end

      ### pages

      def get_page(rev=@current) #{{{
        fname = @cpath + rev.to_i.to_s
        return nil unless File.exist?(fname)
        node = revision(rev)
        StorageObject.new(
          File.read(fname),
          node ? meta_of(node) : {},
          node ? Time.parse(node.attributes['modified']) : nil
        )
      end #}}}

      def del_page #{{{
        return false unless File.exist?(@cpath)
        XML::Smart.modify(linking) do |doc|
          touch doc.find("/main/page[link/@name=\"#{@subject}\"]/@name")
          touch doc.find("/main/page[@name=\"#{@subject}\"]/*/@name")
          doc.find("/main/page[@name=\"#{@subject}\"]").delete_all!
        end
        FileUtils.rm_rf(@cpath)
        true
      end #}}}

      def move_page(new,user) #{{{
        subject = Wiki::Encoding::escape(new)
        npath   = File.join(@path,'Data',subject) + '/'
        return @name if File.exist?(npath) || !File.exist?(@cpath)

        # no modify, because add_page writes linking.xml
        doc = XML::Smart.open(linking)
        doc.find("/main/page[link/@name=\"#{@subject}\"]/@name").map(&:to_s).each do |par|
          storage = Simple.new(@path,Wiki::Encoding::unescape(par))
          page    = storage.get_page or next
          rename  = Wiki::Parser::ORename.new(storage,@name,new)
          text    = Wiki::Parser::PRename.parse(page.data).prepare(rename).output(rename)
          storage.add_page(text,'','Links renamed',page.meta,user)
          touch [par]
        end
        touch doc.find("/main/page[@name=\"#{@subject}\"]/*/@name")

        XML::Smart.modify(linking) do |mdoc|
          mdoc.find("/main/page/link[@name=\"#{@subject}\"]").each { |ele| ele.attributes['name'] = subject }
          mdoc.find("/main/page[@name=\"#{@subject}\"]").each do |ele|
            ele.attributes['name']     = subject
            ele.attributes['user']     = user
            ele.attributes['modified'] = Time.now.to_s
          end
        end
        FileUtils.mv(@cpath,npath)
        @subject = subject
        @name    = new
        @cpath   = npath
        @name
      end #}}}

      def get_meta(meta,rev=@current) #{{{
        node = revision(rev) or return nil
        value(node.find(meta).first)
      end #}}}

      def get_modified(rev=@current) #{{{
        node = revision(rev)
        node ? Time.parse(node.attributes['modified']) : Time.at(0)
      end #}}}

      # eid identifies an editing session, rev_base is the revision the text is based on
      def add_page(text,eid,comment,meta,user,rev_base=@current) #{{{
        FileUtils.mkdir_p(@cpath)
        success = false
        meta = (meta || {}).dup
        XML::Smart.modify(revisions,'<revisions/>') do |doc|
          new  = doc.find('count(/revisions/revision)').to_i + 1
          last = doc.find('/revisions/revision[last()]').first
          if last && File.read(@cpath + (new-1).to_s) == text
            node = last
          else
            attrs = { :eid => eid, :user => user, :modified => Time.now.to_s, :comment => comment }
            if rev_base + 1 != new && !(last && eid != '' && last.attributes['eid'] == eid)
              text, conflict = merge(text,rev_base,new-1)
              attrs[:action] = "Merged#{conflict ? ' with conflict' : ''} #{rev_base}->#{new-1},#{new}"
              meta['conflict'] = 'true' if conflict
            end
            File.write(@cpath + new.to_s,text)
            node = doc.root.add('revision',attrs)
            @current = new
            success = true
          end
          node.children.delete_all!
          meta.each { |k,v| node.add(k.to_s,v.to_s) }
        end
        XML::Smart.modify(linking) do |doc|
          node = doc.find("/main/page[@name=\"#{@subject}\"]").first || doc.root.add('page')
          node.attributes['name']     = @subject
          node.attributes['user']     = user
          node.attributes['modified'] = Time.now.to_s
          # first revision: links in other pages have to appear active
          touch doc.find("/main/page[link/@name=\"#{@subject}\"]/@name") if @current == 1
        end if success
        success
      end #}}}

      def add_links(names) #{{{
        names = names.map { |n| Wiki::Encoding::escape(n) }
        # called whenever a page is shown, so only write when necessary
        return if names == XML::Smart.open(linking).find("/main/page[@name=\"#{@subject}\"]/link/@name").map(&:to_s)
        XML::Smart.modify(linking) do |doc|
          doc.find("/main/page[@name=\"#{@subject}\"]").each do |node|
            old = node.find('link/@name').map(&:to_s)
            touch((old - names) + (names - old))
            node.children.delete_all!
            names.each { |n| node.add('link',{'name' => n}) }
          end
        end
      end #}}}

      def get_links #{{{
        XML::Smart.open(linking).find("/main/page[@name=\"#{@subject}\"]/link/@name").map { |e| Wiki::Encoding::unescape(e.to_s) }
      end #}}}

      def exist?(name); !Simple.new(@path,name).new?; end

      # returns the pages that contain the references: cite => page
      def update_references(references,cites) #{{{
        fname = File.join(@path,'references.xml')
        new = { 'reference' => references, 'cite' => cites }.transform_values { |l| l.map { |n| Wiki::Encoding::escape(n) }.uniq }
        doc = File.exist?(fname) ? XML::Smart.open(fname) : XML::Smart.string('<main/>')
        old = new.keys.to_h { |k| [k,doc.find("/main/page[@name=\"#{@subject}\"]/#{k}/@name").map(&:to_s)] }
        # called whenever a page is shown, so only write when necessary
        if old != new
          XML::Smart.modify(fname,'<main/>') do |mdoc|
            node = mdoc.find("/main/page[@name=\"#{@subject}\"]").first || mdoc.root.add('page',{ 'name' => @subject })
            node.children.delete_all!
            new.each { |k,l| l.each { |n| node.add(k,{ 'name' => n }) } }
            changed = (old['reference'] - new['reference']) + (new['reference'] - old['reference'])
            changed.each { |n| touch mdoc.find("/main/page[@name!=\"#{@subject}\" and cite[@name=\"#{n}\"]]/@name") }
          end
          doc = XML::Smart.open(fname)
        end
        new['cite'].to_h { |n| [n,doc.find("string(/main/page[reference[@name=\"#{n}\"]]/@name)")] }.reject { |_,page| page == '' }
      end #}}}

      ### objects: images, files, applets, graphs

      def get_object(name,type,rev=@current) #{{{
        node = object_revision(name,type,rev) or return nil
        fname = File.join(object_path(name,type),node.attributes['rev'])
        StorageObject.new(
          File.exist?(fname) ? File.binread(fname) : nil,
          meta_of(node),
          Time.parse(node.attributes['time'])
        )
      end #}}}

      def get_object_id(name,type,rev=@current) #{{{
        node = object_revision(name,type,rev) or return nil
        Digest::MD5.hexdigest("#{object_path(name,type)}/#{node.attributes['rev']}/#{node.attributes['time']}")
      end #}}}

      def get_object_modified(name,type,rev=@current) #{{{
        node = object_revision(name,type,rev)
        node ? Time.parse(node.attributes['time']) : Time.at(0)
      end #}}}

      def get_object_meta(name,meta,type,rev=@current) #{{{
        node = object_revision(name,type,rev) or return nil
        value(node.find(meta).first)
      end #}}}

      def get_object_list(type,rev=@current) #{{{
        Dir.glob(File.join(@cpath.gsub(/[\[\]{}*?\\]/) { |m| "\\#{m}" },type.to_s,'*')).filter_map do |d|
          name = File.basename(d)
          node = object_revision(Wiki::Encoding::unescape(name),type,rev) or next
          StorageObject.new(name,meta_of(node),Time.parse(node.attributes['time']))
        end.sort_by { |e| Wiki::Encoding::unescape(e.data) }
      end #}}}

      def add_object(name,data,meta,type,rev=@current) #{{{
        opath = object_path(name,type)
        FileUtils.mkdir_p(opath)
        XML::Smart.modify(opath + '/revisions.xml','<revisions/>') do |doc|
          node = doc.find("/revisions/revision[@text-rev='#{rev.to_i}']").first
          if node.nil?
            node = doc.root.add('revision',{ 'rev' => doc.find('count(/revisions/revision)').to_i + 1, 'text-rev' => rev.to_i })
          end
          node.attributes['state'] = 'active'
          node.attributes['time']  = Time.now.iso8601(6)
          unless meta.nil?
            node.children.delete_all!
            meta.each { |k,v| node.add(k.to_s,v.to_s) }
          end
          File.binwrite(File.join(opath,node.attributes['rev']),data)
        end
      end #}}}

      def add_object_meta(name,meta,type,rev=@current) #{{{
        change_object(name,type,rev) do |node|
          node.attributes['time'] = Time.now.iso8601(6)
          node.children.delete_all!
          meta.each { |k,v| node.add(k.to_s,v.to_s) }
        end
      end #}}}

      def del_object(name,type,rev=@current) #{{{
        change_object(name,type,rev) { |node| node.attributes['state'] = 'deleted' }
      end #}}}

      ### history

      def get_history(last=20) #{{{
        return [] unless File.exist?(revisions)
        counter = [@current-last,0].max
        XML::Smart.open(revisions).find("/revisions/revision[position()>#{counter}]").map do |ele|
          a = ele.attributes
          RevisionObject.new(counter += 1,a['modified'],a['user'],a['comment'],a['action'])
        end
      end #}}}

      def has_diff(rev_from,rev_to)
        get_page(rev_from).data.strip != get_page(rev_to).data.strip
      end

      # list of [:same|:del|:add,text]
      def get_diff(rev_from,rev_to) #{{{
        rev_from, rev_to = [rev_from.to_i,rev_to.to_i].minmax
        old, new = [rev_from,rev_to].map { |r| Simple.words(get_page(r).data) }
        ::Diff::LCS.sdiff(old,new).chunk_while { |a,b| a.action == b.action }.flat_map do |chunk|
          del = chunk.map(&:old_element).join
          add = chunk.map(&:new_element).join
          chunk.first.action == '=' ? [[:same,del]] : [[:del,del],[:add,add]].reject { |_,text| text == '' }
        end
      end #}}}

      private

      def linking;   File.join(@path,'linking.xml');  end
      def revisions; @cpath + 'revisions.xml'; end

      def revision(rev)
        File.exist?(revisions) ? XML::Smart.open(revisions).find("/revisions/revision[#{rev.to_i}]").first : nil
      end

      def object_path(name,type)
        File.join(@cpath,type.to_s,Wiki::Encoding::escape(name))
      end
      def object_xpath(rev)
        "/revisions/revision[@text-rev<=#{rev.to_i}][position()=last() and @state='active']"
      end
      def object_revision(name,type,rev)
        fname = object_path(name,type) + '/revisions.xml'
        File.exist?(fname) ? XML::Smart.open(fname).find(object_xpath(rev)).first : nil
      end
      def change_object(name,type,rev,&blk)
        fname = object_path(name,type) + '/revisions.xml'
        XML::Smart.modify(fname) { |doc| doc.find(object_xpath(rev)).each(&blk) } if File.exist?(fname)
      end

      def value(node)
        case node.to_s
          when 'true'; true
          when 'false'; false
          else node.nil? ? nil : node.to_s
        end
      end
      def meta_of(node)
        node.find('*').to_h { |e| [e.qname.name,value(e)] }
      end

      # pages are cached by the engine as long as revisions.xml is not changed
      def touch(names)
        names.map(&:to_s).each do |n|
          f = File.join(@path,'Data',n,'revisions.xml')
          FileUtils.touch(f) if File.exist?(f)
        end
      end

      def merge(text,base,last) #{{{
        out, status = Dir.mktmpdir do |dir|
          # pages don't end with a newline, but diff3 needs it
          # no get_page, because revisions.xml is locked
          old = lambda { |rev| File.exist?(@cpath + rev.to_i.to_s) ? File.read(@cpath + rev.to_i.to_s) : '' }
          { 'mine' => text, 'base' => old.call(base), 'last' => old.call(last) }.each do |name,data|
            File.write(File.join(dir,name),data + "\n")
          end
          Open3.capture2('diff3','-a','-m','-L','MINE','-L','BASE','-L','LAST','mine','base','last',:chdir => dir)
        end
        out = out.force_encoding('UTF-8').chomp
        return [out,false] if status.exitstatus == 0
        out = out.gsub(/^\|{7} BASE\n.*?^=======\n/m,"\n-----\n!!Version 2:!!\n")
        out = out.gsub(/^<{7} MINE\n/,"\n-----\n!!Version 1:!!\n")
        out = out.gsub(/^>{7} LAST(\n|\z)/,"\n-----\n")
        [out,true]
      end #}}}
    end
  end
end
