# Please see the LICENSE.GPL file for copyright and distribution information
module Didaktiki
  # Names of pages and objects are markup, so they are always returned from blocks.
  class View < CEWebS::View
    def initialize(c)
      @c = c
      @strings = c.strings
    end

    def s(name); @strings.sfind(name); end

    def message(name); div_ s(name); end

    # pages that contain links to the current one, most important first
    def backlink_names #{{{
      doc = XML::Smart.open(File.join(@c.path,'linking.xml'))
      doc.find("/main/page[link/@name=\"#{@c.storage.subject}\"]").map { |e|
        [e.find('count(*)').to_i,Time.parse(e.attributes['modified']).to_i,e.attributes['name']]
      }.sort.reverse.map { |e| Wiki::Encoding::unescape(e[2]) }
    end #}}}

    def show(content,text,conflict) #{{{
      div_ s('conflict'), :class => 'urgent' if conflict
      links = backlink_names
      if links.any? || @c.compartment != ''
        max  = @c.custom.find('number(/custom/backlinks/@count)').to_i
        size = @c.custom.find('number(/custom/backlinks/@size)').to_i
        div_ :class => 'align-right border-bottom margin-bottom-huge' do
          text_ @c.compartment + ' '
          links.first(max).each do |name|
            short = ReDel::XHTML::unweb(name)
            short = "#{short[0,size-7]}...#{short[-3..-1]}" if short.length > size && size > 7
            a_peg_ short, :href => @c.link('show',name)
          end
          a_peg_ '...', :href => @c.link('backlinks') if links.length > max
          nil
        end
      end
      text_ content
      div_ :class => 'float-off'
      words = text.scan(/[[:alnum:]]+/).length
      div_(:class => 'margin-top-huge border-top didaktiki-page-stats') do
        @strings.sffind('status') % [@c.storage.get_modified.strftime(s('statusdate')), words]
      end
      discuss_script
    end #}}}

    # the form is moved to whatever is discussed
    def discuss_script #{{{
      div_ :id => 'discuss_form', :class => 'invisible' do
        form_ :id => 'CEWebS_discuss', :action => @c.link('discuss'), :method => 'post' do
          input_ :type => 'hidden', :name => 'CEWebS_id', :value => ''
          div_ { input_ :class => 'size-max border', :type => 'text', :name => 'CEWebS_comment', :value => '' }
          div_ { input_ :type => 'submit', :value => h_!(s('submit')) }
          nil
        end
        nil
      end
      javascript_ <<~end
        function discuss(id) {
          var form = document.getElementById('CEWebS_discuss');
          form.elements['CEWebS_id'].value = id;
          document.getElementById('discuss_' + id).appendChild(form);
          form.elements['CEWebS_comment'].focus();
        }
      end
    end #}}}

    def diff(changes) #{{{
      classes = { :add => 'background-baseB', :del => 'background-baseA line-through' }
      changes.each do |type,text|
        type == :same ? lines(text) : span_(:class => classes[type]) { lines(text) }
      end
      nil
    end #}}}
    def lines(text) #{{{
      text.split("\n",-1).each_with_index do |line,i|
        br_ if i > 0
        text_ line
      end
      nil
    end #}}}

    def backlinks #{{{
      h1_ { h_!(s('backlinks')) % capture_! { a_(:href => @c.link('show')) { @c.what } } }
      links = backlink_names
      return div_(s('backlinksempty')) if links.empty?
      ul_ do
        links.each { |name| li_ { a_(:href => @c.link('show',name)) { name }; nil } }
        nil
      end
    end #}}}

    def pages #{{{
      doc = XML::Smart.open(File.join(@c.path,'linking.xml'))
      exceptions = @c.custom.find('/custom/exceptions/exception').map { |e| Wiki::Encoding::escape(e.to_s) }
      linked = doc.find('/main/page/link/@name').map(&:to_s)
      cell = { :class => 'margin-left-big margin-right-big' }

      div_(:class => 'margin-top-huge') do
        text_ h_!(s('pagesintro')) + ' '
        a_peg_ s('exportwiki'), :href => @c.link('exportwiki',nil,'file')
      end
      table_ :id => 'pages', :class => 'margin-top-huge' do
        thead_ do
          tr_ do
            ['header_name','header_author','header_changed','plock_short','alock_short','header_orphan'].each { |n| th_ s(n), :class => 'border align-left' }
            nil
          end
        end
        tbody_ do
          list = doc.find('/main/page').sort_by { |e| Wiki::Encoding::unescape(e.attributes['name']).downcase }
          list.each do |ele|
            name = Wiki::Encoding::unescape(ele.attributes['name'])
            page = @c.storage(name).get_page
            tr_ do
              td_ cell do
                page ? a_(:href => @c.link('show',name)) { name } : text_(name)
                nil
              end
              td_ ele.attributes['user'].to_s, cell
              td_ Time.parse(ele.attributes['modified']).strftime(s('pagesmodified')), cell
              td_ page && page.meta['plock'] ? 'X' : '', cell
              td_ page && page.meta['alock'] ? 'X' : '', cell
              td_ cell do
                unless linked.include?(ele.attributes['name']) || exceptions.include?(ele.attributes['name'])
                  span_ s('orphan'), :class => 'urgent'
                  space_
                  a_peg_ s('delete'), :onclick => 'event.preventDefault(); CEWebS.confirm(this)', :'data-confirm' => h_!(s('deletewarn')), :href => @c.link('delete',name), :'data-post' => 'true'
                end
                nil
              end
            end
          end
          tr_ { td_ { em_ s('pagesempty'); nil }; nil } if list.empty?
          nil
        end
      end
    end #}}}

    def versions #{{{
      div_(:class => 'margin-bottom-huge') { @strings.sffind('versionsintro') }
      div_(:class => 'margin-bottom-big') { @strings.sffind('diffdesc') }
      current = @c.storage.current
      cell = { :class => 'margin-left-huge' }
      form_ :action => @c.link('diff'), :method => 'post' do
        div_(:class => 'margin-bottom-huge') { input_ :type => 'submit', :value => s('diff') }
        table_ do
          thead_ do
            tr_ do
              td_
              td_ s('difffrom'), cell
              td_ s('diffto'), cell
              td_
              td_
              nil
            end
          end
          tbody_ do
            @c.storage.get_history(@c.custom.find('number(/custom/revisions)').to_i).reverse_each do |ele|
              tr_ do
                td_(:class => 'margin-left-huge nowrap') do
                  text_ h_!(s('revision')) + ' '
                  a_ ele.rev, :href => @c.link('versionshow') + "&amp;CEWebS_rev=#{ele.rev}"
                end
                td_(cell) { input_ :type => 'radio', :name => 'CEWebS_from', :value => ele.rev, :checked => (ele.rev == current ? 'checked' : nil) }
                td_(cell) { input_ :type => 'radio', :name => 'CEWebS_to', :value => ele.rev, :checked => (ele.rev == current-1 || current == 1 ? 'checked' : nil) }
                td_ Time.parse(ele.modified).strftime(s('statusdate')), cell
                td_(cell) do
                  text_ h_!("#{ele.user} - #{ele.comment} ")
                  span_ "(#{ele.action})", :class => 'urgent' if ele.action
                  nil
                end
              end
            end
            nil
          end
        end
      end
    end #}}}

    def edit(text,active) #{{{
      storage = @c.storage
      page = storage.get_page
      meta = page ? page.meta : { 'plock' => @c.compartment != '' }
      text = page ? page.data : "== #{@c.what}\n\n\n" if text.to_s == ''
      eid  = @c.r.raw('eid').to_s =~ /\A\h{32}\z/ ? @c.r.raw('eid') : CEWebS::key

      hidden = lambda do |*names|
        input_ :type => 'hidden', :name => 'CEWebS_rev', :value => storage.current
        input_ :type => 'hidden', :name => 'CEWebS_eid', :value => eid
        names.each { |n| input_ :type => 'hidden', :name => "CEWebS_#{n}", :value => '' }
      end

      div_ :id => 'icontent' do
        form_ :id => 'CEWebSEdit', :action => @c.link('save'), :method => 'post' do
          hidden.call
          # browsers drop the first newline
          textarea_(:id => 'CEWebS_text', :name => 'CEWebS_text', :class => 'monospace border size-max', :rows => '30', :cols => '45') { "\n" + text }
          div_(:class => 'margin-bottom-big') { input_ :type => 'submit', :value => s('submit') }
          div_ :class => 'margin-bottom-small' do
            %w{help configuration images files}.each { |t| a_peg_ s(t), :href => "javascript:activate('#{t}')"; space_ }
            nil
          end
          div_ :id => 'configuration', :class => 'border' do
            { 'plock' => 'plock', 'alock' => 'alock', 'notexport' => 'exportnotpossible', 'discussion' => 'discussion' }.each do |name,string|
              div_ do
                input_ :type => 'checkbox', :name => "CEWebS_#{name}", :value => 'true', :checked => (meta[name] ? 'checked' : nil)
                text_ ' ' + h_!(s(string))
              end
            end
            div_ :class => 'border-top' do
              text_ h_!(s('name')) + ': '
              input_ :type => 'text', :name => 'CEWebS_name', :value => @c.what
              text_ ' ' + h_!(s('name_exp'))
            end
          end
        end

        width = @c.custom.find('number(/custom/object/@maxwidth)').to_i
        objects('images','CEWebSImage','image',hidden) do
          select_ :name => 'CEWebS_max' do
            0.upto(7) { |i| option_ "#{width-i*width/10}#{s('imagespx')}", :value => i }
            nil
          end
        end
        objects('files','CEWebSFile','file',hidden) do
          select_ :name => 'CEWebS_lock' do
            option_ s('fileslocked'), :value => 'true'
            option_ s('filesunlocked'), :value => 'false'
            nil
          end
        end
        div_(:id => 'help', :class => 'border') { @strings.sffind('helptext') }
      end

      # the text fills the page, the panels are at its bottom. All panels share one grid cell, the hidden
      # ones still take up space, so the cell is as high as the highest of help and configuration.
      # Images and files do not count (contain), they fill the cell and their lists scroll.
      style_ <<~end
        #content { box-sizing: border-box; height: 100%; display: flex; flex-direction: column; }
        #icontent { flex: 1 1 auto; min-height: 0; display: grid; grid-template-columns: 100%; grid-template-rows: minmax(10em,1fr) auto auto auto; }
        #CEWebSEdit { display: contents; }
        #CEWebS_text { box-sizing: border-box; height: 100%; resize: none; }
        #configuration, #images, #files, #help { grid-row: 4; grid-column: 1; box-sizing: border-box; }
        #help > ul { margin-bottom: 0; }
        #images, #files { contain: size; display: flex; flex-direction: column; }
        #images table, #files table { display: block; flex: 1 1 auto; min-height: 0; overflow-y: auto; }
      end

      javascript_ <<~end
        function activate(on) {
          ['images','files','help','configuration'].forEach(function(id) { document.getElementById(id).style.visibility = (id == on ? '' : 'hidden'); });
        }
        function submitObject(form) {
          document.forms[form].CEWebS_text.value = document.forms['CEWebSEdit'].CEWebS_text.value;
        }
        function delObject(what,form) {
          document.forms[form].CEWebS_del.value = what;
          submitObject(form);
          document.forms[form].submit();
        }
        function changeLock(what,form,lock) {
          document.forms[form].CEWebS_meta.value = what;
          document.forms[form].CEWebS_meta_lock.value = lock;
          submitObject(form);
          document.forms[form].submit();
        }
        activate("#{active}");
      end
    end #}}}

    # form for uploading something, and everything that has been uploaded
    def objects(type,form,command,hidden) #{{{
      cell = { :class => 'align-bottom margin-right-big' }
      div_ :id => type do
        form_ :id => form, :action => @c.link(command), :method => 'post', :onsubmit => "submitObject('#{form}');", :enctype => 'multipart/form-data' do
          hidden.call('text','del','meta','meta_lock')
          div_ :class => 'border-bottom' do
            input_ :type => 'file', :name => 'CEWebS_file'
            space_
            yield
            space_
            input_ :type => 'submit', :value => s('submit')
          end
        end
        table_ do
          @c.storage.get_object_list(type.to_sym).each do |ele|
            name = Wiki::Encoding::unescape(ele.data)
            id   = ele.data.gsub("'","\\\\'")
            tr_ do
              if type == 'files'
                td_ cell do
                  a_(:href => "javascript:changeLock('#{id}','#{form}','#{!ele.meta['lock']}')") { small_img_ ele.meta['lock'] ? 'locked' : 'unlocked' }
                  nil
                end
              end
              td_(cell) { name }
              td_ "#{ele.meta['width']}x#{ele.meta['height']}", cell if type == 'images'
              td_(cell) { a_peg_ s('delete'), :href => "javascript:delObject('#{id}','#{form}')" }
              td_(:class => 'align-bottom important') { "[#{command}:#{name}|#{h_!(s("#{type}description"))}]" }
            end
          end
          nil
        end
      end
    end #}}}

    def export(style,content) #{{{
      text_ "<!DOCTYPE html>\n"
      html_ do
        head_ do
          meta_ :charset => 'utf-8'
          title_ { @c.what }
          link_ :rel => 'stylesheet', :href => style, :type => 'text/css' if style != ''
          nil
        end
        body_(:id => 'content') { content }
      end
    end #}}}
  end
end
