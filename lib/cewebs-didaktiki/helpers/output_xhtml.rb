# Please see the LICENSE.GPL file for copyright and distribution information
require 'json'
require 'open3'
require 'securerandom'

module Wiki
  class Parser
    # pages of the wiki
    class XHTML < ReDel::HTML
      attr_reader :discussion_pos

      # c is added to links, in order to stay in a compartment
      def initialize(storage,rev,strings,persons,c='',discussion=false) #{{{
        super()
        @storage = storage
        @rev = rev
        @strings = strings
        @persons = persons
        @c = c
        @discussion = discussion
        @discussion_pos = []
        @links = []
        @references = []
        @cites = []
        @figures = {}
        @formulas = {}
        @graphs = {}
        @tables = {}
        @figure = 0
        @sections = []
        @section = -1
        @toc = false
        @columns = 0
        @stream = -1
      end #}}}

      ### everything that can be referenced before it occurs

      def finish_prepare #{{{
        @cites = @storage.update_references(@references,@cites)
        @figure = 0
      end #}}}
      def finish_output; @storage.add_links(@links.compact); end

      (1..3).each do |level|
        define_method("mPP_SECTION#{level}") { |data| @sections << [level,data[1]] unless data.nil? }
      end
      def mPP_TOC(data) @toc = true; end
      def mPP_COLUMN(data) @columns += 1; end
      def mPP_DIGRAPH(data) @graphs[data[1]] = @graphs.length + 1; end
      def mPP_FORMULA2(data) @formulas[data[1]] = @formulas.length + 1 unless data[1].nil?; end
      def mPP_TABLE(data) @tables[data[2][0]] = @tables.length + 1 unless data[2].nil?; end
      def mPP_REF(data) @references << data[0]; end
      def mPP_CITE(data) @cites << data[0]; end
      def mPP_IMAGE(data) #{{{
        return if data[1][1] == ''
        @figure += 1
        oid = @storage.get_object_id(data[1][0],:images,@rev)
        @figures[oid] = @figure unless oid.nil?
      end #}}}

      # text of the page with a new comment, which always is a paragraph of its own
      def add_comment(text,id,comment) #{{{
        position = @discussion_pos[id] or return
        text   = text.b
        before = text[0,position]
        rest   = text[before.length..]
        rest   = rest.sub(/\A[\t ]*(\n+|\z)/,'') unless before == '' || before.end_with?("\n")
        gap    = if before.match?(/(\A|\n[\t ]*\n)\z/) then ''
          else before.end_with?("\n") ? "\n" : "\n\n"
        end
        (before + gap + comment.b + "\n\n" + rest).force_encoding('UTF-8')
      end #}}}

      private

      def escape(name); Wiki::Encoding::escape(name); end
      def string(name); @strings.sfind(name); end

      def after(node,cls=nil,offset=0) #{{{
        return unless @discussion
        @discussion_pos << position(node) + offset
        id = @discussion_pos.length - 1
        div_ :id => "discuss_#{id}", :class => cls do
          a_ :href => "javascript:discuss(#{id})" do
            icon 'internet-group-chat', string('comment')
          end
          nil
        end
        nil
      end #}}}
      def icon(name,text) #{{{
        img_ :class => 'align-top', :src => "CEWebS://small/icon/#{name}", :width => 16, :height => 16, :alt => text, :title => text
      end #}}}
      def missing(text) #{{{
        img_ :src => 'CEWebS://large/icon/image-missing', :width => 22, :height => 22, :alt => text
      end #}}}
      # [1], with a link to whatever has this number
      def number(color,link,text) #{{{
        span_ :class => "background-base#{color}" do
          text_ '['
          text ? a_(:href => link) { text.to_s } : text_('?')
          text_ ']'
        end
      end #}}}
      def resource(type,name) #{{{
        "CEWebS://self/file/aresource#{@c}&amp;CEWebS_type=#{type}&amp;CEWebS_file=#{escape(name)}&amp;CEWebS_what=#{@storage.subject}&amp;CEWebS_rev=#{@rev}"
      end #}}}

      ### structure

      def heading(level,text) #{{{
        element_! "h#{level}", :id => escape(text) do
          a_ :id => "section_#{@section += 1}"
          text_ text
          if @toc
            text_ ' '
            a_ :class => 'noprint', :href => '#toc' do
              img_ :src => 'CEWebS://small/icon/go-up', :width => 16, :height => 16, :alt => '(up)'
            end
          end
          nil
        end
      end #}}}

      def P_TOC(data) #{{{
        div_ :class => 'border important' do
          a_ :id => 'toc'
          @sections.each_with_index do |(level,text),i|
            div_ do
              indent(level-1) do
                strong_ { '&#8226;' } if level > 1
                space_ if level > 1
                element_!(level > 1 ? 'span' : 'strong') { a_(:href => "#section_#{i}") { text }; nil }
                nil
              end
              nil
            end
          end
          nil
        end
      end #}}}
      def indent(level,&blk) #{{{
        return blk.call if level == 0
        div_(:class => 'margin-left-huge') { indent(level-1,&blk); nil }
      end #}}}

      def P_COLUMNS(data) #{{{
        div_ :class => ["n#{@columns}",data[0] ? 'border' : nil,data[1] ? 'columns-centered' : 'columns'].compact.join(' ') do
          div_ { yield }
          div_ :class => 'float-off'
          nil
        end
      end #}}}
      def P_COLUMN(data) div_(:class => 'column') { yield }; end

      def P_CODE(data,node) #{{{
        code(data[:data].gsub(/\[file:([^\]]+)\]/) {
          ReDel::XHTML::web(@storage.get_object($1,:files,@rev).data.dup.force_encoding('UTF-8').scrub) rescue ''
        })
        after node
      end #}}}

      def P_BLOCKQUOTE(data,node) #{{{
        div_ :class => 'margin-left-huge margin-right-huge' do
          div_(:class => 'margin-left-huge margin-right-huge') { yield }
          nil
        end
        after node
      end #}}}

      def P_TABLE(data,node) #{{{
        label, caption = data[2]
        table = lambda do
          cls = [label ? nil : 'margin-bottom-huge',data[0] ? 'border' : nil].compact
          table_(:class => cls.empty? ? nil : cls.join(' ')) { yield }
          nil
        end
        if label
          div_ :class => 'center margin-top-big margin-bottom-big' do
            a_ :id => "table_#{@tables[label]}"
            table.call
            description 'D', "#{string('table')} #{@tables[label]}", caption
          end
        elsif data[1]
          div_(:class => 'center') { table.call }
        else
          table.call
        end
        after node
      end #}}}
      def P_TR(data) tr_ { yield }; end
      def P_TD(data) #{{{
        element_!(data[2] ? 'th' : 'td',data[0].merge(:class => "margin-right-big margin-left-big #{data[1]}".strip)) { yield }
      end #}}}
      def P_TAB(data) number('D',"#table_#{@tables[data]}",@tables[data]); end

      def description(color,label,text) #{{{
        div_ :class => 'margin-top-big' do
          em_ do
            span_(:class => "background-base#{color}") { "#{label}:" }
            text_ " #{text}"
          end
          nil
        end
        nil
      end #}}}

      ### links

      def P_LINK(data) #{{{
        @links << data[0]
        anchor = data[1] == '' ? '' : "##{escape(data[1])}"
        if @storage.exist?(data[0])
          a_(:href => "CEWebS://self/document/show#{@c}&amp;CEWebS_what=#{escape(data[0])}#{anchor}") { yield }
        else
          a_(:class => 'urgent', :href => "CEWebS://self/document/edit#{@c}&amp;CEWebS_what=#{escape(data[0])}&amp;CEWebS_back=#{@storage.subject}#{anchor}") { yield }
        end
      end #}}}
      def P_LINK_MAIL(data,&blk) external("mailto:#{data}",&blk); end
      def P_LINK_WEB(data,&blk)  external(data,:target => '_blank', :rel => 'noopener',&blk); end
      def external(link,attrs={}) #{{{
        text_ '&#171;'
        a_({:href => link}.merge(attrs)) { yield }
        text_ '&#187;'
      end #}}}
      def P_FILE(data) #{{{
        a_(:href => "CEWebS://self/file/afile#{@c}&amp;CEWebS_what=#{@storage.subject}&amp;CEWebS_rev=#{@rev}&amp;CEWebS_file=#{escape(data)}") { yield }
      end #}}}

      def P_REF(data,node) #{{{
        dl_ :class => 'margin-top-zero margin-bottom-zero' do
          dt_ do
            span_ :class => 'background-baseB' do
              a_ :id => "reference_#{escape(data[0])}"
              text_ data[0]
            end
            nil
          end
          dd_ { yield }
          nil
        end
        after node
      end #}}}
      def P_CITE(data) #{{{
        ref = escape(data[0])
        span_ :class => 'background-baseB' do
          text_ '['
          if @cites.key?(ref)
            a_(:href => "CEWebS://self/document/show#{@c}&amp;CEWebS_what=#{@cites[ref]}#reference_#{ref}") { data[0] }
            text_ ", #{data[1]}" unless data[1] == ''
          else
            text_ '?'
          end
          text_ ']'
        end
      end #}}}

      ### compartments

      def compartment(id,text,details=nil) #{{{
        li_ do
          a_(:href => "CEWebS://self/document/show&amp;CEWebS_c=#{id}") { text }
          text_ " (#{details})" if details
        end
        nil
      end #}}}
      def compartments(list) #{{{
        return if list.empty?
        ul_ :class => 'margin-top-zero margin-bottom-zero' do
          list.each { |e| compartment(*e) }
          nil
        end
      end #}}}
      # persons that are neither admins nor limited
      def users; @persons.find('/persons/person').select { |p| CEWebS::Person::role(p) == 'false' }; end
      # first of every value
      def members(*attributes) #{{{
        users.map { |e| attributes.map { |a| e.attributes[a].to_s } }.uniq.reject { |e| e.include?('') }
      end #}}}

      def P_COMPARTMENT(data) a_(:href => "CEWebS://self/document/show&amp;CEWebS_c=#{escape(data)}") { yield }; end
      def P_USER_COMPARTMENTS(data) #{{{
        list = users.select { |u| data.nil? || u.attributes['group'] == data }
        compartments(list.map { |u| [escape(u.attributes['id']),ReDel::XHTML::web(CEWebS::Person::name(u))] })
      end #}}}
      def P_TEAM_COMPARTMENTS(data) #{{{
        teams = members('group','team').select { |g,_| data.nil? || g == data }.sort_by { |g,t| [g.to_i,t.to_i] }
        compartments(teams.map { |g,t|
          names = @persons.find('/persons/person').select { |p| p.attributes['group'] == g && p.attributes['team'] == t }
          [
            "g#{escape(g)}t#{escape(t)}",
            data.nil? ? string('groupteam') % [g,t] : string('team') % t,
            names.map { |p| ReDel::XHTML::web(CEWebS::Person::name(p)) }.join(', ')
          ]
        })
      end #}}}
      def P_GROUP_COMPARTMENTS(data) #{{{
        compartments(members('group').flatten.sort_by(&:to_i).map { |g| ["g#{escape(g)}",string('group') % g] })
      end #}}}

      ### content of other services

      def P_INCLUDE(data)  include_('span',data); end
      def P_PINCLUDE(data) include_('div',data); end
      def include_(element,data) #{{{
        id = "include_#{SecureRandom.hex(8)}"
        element_! element, :id => id
        javascript_ <<~JS
          fetch("CEWebS://#{data[:service]}/chunk/#{data[:command]}".replace(/&amp;/gi,'&'), {
            method: 'post',
            body: new URLSearchParams(#{data[:parameters].gsub('&amp;','&').to_json})
          }).then(function(r) { return r.text(); }).then(function(text) { document.getElementById('#{id}').innerHTML = text; });
        JS
      end #}}}

      ### media

      def P_STREAM(data) #{{{
        video_ :id => "stream_#{@stream += 1}", :height => 406, :width => 720, :controls => 'controls', :src => data
      end #}}}
      def P_ABBR(data) abbr_(:title => data) { yield }; end

      def P_IMAGE(data,node) #{{{
        name, caption = data[1]
        position = {
          'left'        => nil,
          'float-right' => 'float-right margin-left-huge center',
          'float-left'  => 'float-left margin-right-huge center'
        }.fetch(data[0],'center')
        @figure += 1
        div_ :class => "#{position} margin-bottom-big margin-top-big".strip do
          a_ :id => "image_#{@figure}" unless caption == ''
          if image = @storage.get_object(name,:images,@rev)
            img_ :class => data[2] ? 'border' : nil, :src => resource('image',name), :width => image.meta['width'], :height => image.meta['height'], :alt => caption
          else
            missing caption
          end
          description 'C', "#{string('figure')} #{@figure}", caption unless caption == ''
        end
        after node
      end #}}}
      def P_FIGURE(data) #{{{
        figure = @figures[@storage.get_object_id(data,:images,@rev)]
        number 'C', "#image_#{figure}", figure
      end #}}}

      def P_APPLET(data,node) #{{{
        name, caption = data[1]
        div_ :class => 'center margin-bottom-big margin-top-big' do
          if applet = @storage.get_object(name,:applets,@rev)
            jar = applet.meta['type'] == 'jar'
            size = { :width => applet.meta['width'], :height => applet.meta['height'] }
            object_ size.merge(jar ? { :classid => "java:#{applet.meta['cname']}" } : { :type => 'application/x-shockwave-flash', :data => resource('applet',name) }) do
              param_ :name => jar ? 'archive' : 'movie', :value => resource('applet',name)
            end
          else
            missing caption
          end
          div_(:class => 'margin-top-big') { em_ { "#{string('applet')}: #{caption}" }; nil } unless caption == ''
          nil
        end
        after node
      end #}}}

      def P_DIGRAPH(data) #{{{
        tool, name, graph = data
        graph = graph.gsub(/\[\[([^\]]+)\]\]/) { "CEWebS://self/document/show&CEWebS_what=#{escape($1.split('|',2)[0])}" }
        png, err, status = Open3.capture3(tool,'-Tpng',:stdin_data => graph,:binmode => true)
        map = status.success? ? Open3.capture3(tool,'-Tcmapx',:stdin_data => graph)[0].force_encoding('UTF-8') : ''
        map = '' unless map.include?('<area')
        text_ map
        div_ :class => 'margin-bottom-big margin-top-big' do
          a_ :id => "graph_#{name}"
          if status.success?
            width, height = ReDel::Image::size(png)
            # a new object also is a new revision for the cache of the engine
            old = @storage.get_object(name,:graphs,@rev)
            @storage.add_object(name,png,{ 'width' => width, 'height' => height },:graphs,@rev) if old.nil? || old.data != png
            img_ :src => resource('graph',name), :usemap => map == '' ? nil : "##{name}", :width => width, :height => height, :alt => "#{string('graph')} #{@graphs[name]}"
          else
            missing name
            div_ err.force_encoding('UTF-8').scrub
            nil
          end
        end
      end #}}}
      def P_GRAPH(data) number('G',"#graph_#{data}",@graphs[data]); end

      def P_FORMULA2(data,node) #{{{
        tex, label = data
        if label
          div_ :class => 'center' do
            a_ :id => "formula_#{@formulas[label]}"
            formula "\\[#{tex}\\]"
            div_ { em_ { "#{string('formula')} #{@formulas[label]}" }; nil }
            nil
          end
        else
          formula "\\[#{tex}\\]"
        end
        after node, 'margin-bottom-huge'
      end #}}}
      def P_FORMULA(data) #{{{
        number 'C', "#formula_#{@formulas[data]}", @formulas[data] && "#{string('formula')} #{@formulas[data]}"
      end #}}}

      ### exports

      def P_EXPORTHTML(data)       export('html',"&amp;CEWebS_style=#{escape(data)}"); end
      def P_EXPORTHTMLINDEX(data)  export('html',"&amp;CEWebS_asindex=&amp;CEWebS_style=#{escape(data)}"); end
      def P_EXPORTHTMLSINDEX(data) export('html',"&amp;CEWebS_asindex=&amp;CEWebS_sort=&amp;CEWebS_style=#{escape(data)}"); end
      def P_EXPORTLATEX(data)      export('latex'); end
      def P_EXPORTLATEXINDEX(data) export('latex','&amp;CEWebS_asindex='); end
      def export(type,parameters='') #{{{
        div_ do
          a_ :href => "CEWebS://self/file/#{type}#{@c}&amp;CEWebS_what=#{@storage.subject}#{parameters}" do
            icon 'document-save-as', string("export#{type}")
            text_ " #{string("export#{type}")}"
          end
          nil
        end
      end #}}}
    end
  end
end
