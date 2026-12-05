module Wiki
  class Parser

    class LaTeX < ReDel::Output
      def initialize(storage,rev,strings,miw,cites,refs)
        @storage = storage
        @rev = rev
        @strings = strings
        @prevMarg = false
        @miw = miw
        @cites = cites
        @refs = refs
        @tab_count = -1
        @row_heading = {}
        @cols = {}
        @start = true
        @formula = 0
        @formulas = {}
      end

      def finish_prepare
        @tab_count = -1
      end

      def string(c,current,tree,data)
        return data if tree[current-1].class == ReDel::OpenTag && tree[current-1].type =~ /^P_RAW/
        temp = data.clone
        temp.gsub!(/\\/,"$\\backslash$")
        temp.gsub!(/\{/,"\\{")
        temp.gsub!(/\}/,"\\}")
        temp.gsub!(/&amp;/,"\\\\&")
        temp.gsub!(/([\n\r\t ;:]|^)&quot;/,"\\1\\hbox{''}")
        temp.gsub!(/&quot;/,"\\hbox{``}")
        temp.gsub!(/&lt;/,"<")
        temp.gsub!(/&gt;/,">")
        temp.gsub!(/\#/,"\\#")
        temp.gsub!(/_/,"\\_")
        temp.gsub!(/%/,"\\%")
        temp.gsub!(/LaTeX/,"\\LaTeX{}")
        temp.gsub!(/TeX(?!\{)/,"\\TeX{}")
        temp
      end

      def mOP_CHARS(data)
        case data
          when "___"
            "~"
          when "..."
            "\\ldots"
          when "---"
            "---"
          when "--"
            "--"
          when "->", "-&gt;"
            "$\\rightarrow$"
          when "<-", "&lt;-"
            "$\\leftarrow$"
          when "<=", "&lt;="
            "$\\Leftarrow$"
          when "=>", "=&gt;" 
            "$\\Rightarrow$"
          when "<->", "&lt;-&gt;" 
            "$\\leftrightarrow$"
          when "<=>", "&lt;=&gt;" 
            "$\\Leftrightarrow$"
          when "<-'", "&lt;-'", "&lt;-&apos;" 
            "$\\hookleftarrow$"
          else 
            ""
        end  
      end

      def mOP_SECTION1(data) 
        res = ''
        if @start
          res << "% !Mode:: \"TeX:UTF-8:Hard\"\n"
          res << "% LaTeX export by DIDAKTIKI\n\n"
          @start = false
        end  
        res << "\\section#{data[0] == true ? '*' : ''}{#{data[1]}}\n\\label{sec:#{Wiki::Encoding::latex(data[1])}}\n\n" unless data.nil?; 
        res
      end
      def mOP_SECTION2(data) "\\subsection#{data[0] == true ? '*' : ''}{#{data[1]}}\n\\label{sec:#{Wiki::Encoding::latex(data[1])}}\n\n" unless data.nil?; end
      def mOP_SECTION3(data) "\\subsubsection#{data[0] == true ? '*' : ''}{#{data[1]}}\n\\label{sec:#{Wiki::Encoding::latex(data[1])}}\n\n" unless data.nil?; end
      
      def mOP_SEPARATOR(data) "\\hrule\n\n"; end
      
      def mOP_CODE(data) 
        temp = data[:data].gsub(/\[file:([^\]]+)\]/) do |m|
          @storage.get_object($1,:files,@rev).data rescue ""
        end
        begin
          out = ""; props = ""
          props << "label=#{data[:label]}" unless data[:label] == ""
          props << "#{props.length > 0 ? ',' : ''}caption={#{data[:caption]}}" unless data[:caption] == ""
          props = "[#{props}]" if props != ""
          out << "\\lstset{language=#{data[:language]}}\n" if data[:language] != "" 
          out << "\\begin{lstlisting}#{props}\n"
        end
        out << ReDel::XHTML::unweb(temp)
      end
      def mCP_CODE(data) "\\end{lstlisting}\n\n"; end
      
      def mOP_P(c,current,tree,data) 
        @prevMarg = (!tree[current-1].is_a?(String) && tree[current-1].type =~ /^P_[OUD]L\d$|^P_BLOCKQUOTE$|^P_CODE$|^P_IMAGE$/)
        ""
      end  
      def mCP_P(c,current,tree,data)
        following = tree[current+1].respond_to?(:type) ? tree[current+1].type : ''
        case data
          when 1
            nextPara = (following == "P_P")
            nextSect = (following =~ /^P_SECTION\d$/)
            if @prevMarg
              ""
            else  
              out = (nextPara ? "~\\\\\n" : "\n")
              out << (nextSect ? "\n" : "")
            end  
          when 2 then "\n\n"
          else
            "\n\n\n"
        end 
      end

      def mOP_LINK(data) raise ReDel::TagContentSkipError; end
      def mCP_LINK(data) "#{@strings.sfind('page')}~\\pageref{sec:#{Wiki::Encoding::latex(data[1] == "" ? data[0] : data[1])}}" end
      
      def mOP_LINK_CEWEBS(data) ""; end
      def mCP_LINK_CEWEBS(data) "" end
      
      def mOP_LINK_MAIL(data) "\\href{mailto:#{data}}{"; end
      def mCP_LINK_MAIL(data) "}"; end

      def mOP_LINK_WEB(data) "\\href{#{data}}{"; end
      def mCP_LINK_WEB(data) "}"; end
      # no hover in a pdf, so the explanation follows in brackets, escaped like any text
      def mCP_ABBR(data) " (#{string(nil,1,[nil],data)})"; end
      
      def mOP_FILE(data) ""; end
      def mCP_FILE(data) ""; end
      
      def mOP_COMMENT(data) raise ReDel::TagContentSkipError; end
      
      def mOP_EM(data) "\\textit{"; end
      def mCP_EM(data) "}"; end
      
      def mOP_STRONG(data) "\\textbf{"; end
      def mCP_STRONG(data) "}"; end
      
      def mOP_TT(data) "\\texttt{"; end
      def mCP_TT(data) "}"; end

      def mOP_DL(data) "\\begin{description}\n"; end
      def mCP_DL(data) "\\end{description}\n\n"; end
      def mOP_LD(c,current,tree,data) "  \\item[#{string(c,current,tree,data)}:]~"; end
      def mCP_LD(data) ""; end

      def mOP_UL1(data) "\\begin{itemize}\n"; end
      def mCP_UL1(data) "\\end{itemize}\n\n"; end
      def mOP_LU1(data) "  \\item "; end
      def mCP_LU1(data) ""; end
      def mOP_UL2(data) "  \\begin{itemize}\n"; end
      def mCP_UL2(data) "  \\end{itemize}\n\n"; end
      def mOP_LU2(data) "    \\item "; end
      def mCP_LU2(data) ""; end
      def mOP_UL3(data) "    \\begin{itemize}\n"; end
      def mCP_UL3(data) "    \\end{itemize}\n\n"; end
      def mOP_LU3(data) "        \\item "; end
      def mCP_LU3(data) ""; end
      
      def mOP_OL1(data) "\\begin{enumerate}\n"; end
      def mCP_OL1(data) "\\end{enumerate}\n\n"; end  
      def mOP_LO1(data) "  \\item "; end            
      def mCP_LO1(data) ""; end                
      def mOP_OL2(data) "  \\begin{enumerate}\n"; end
      def mCP_OL2(data) "  \\end{enumerate}\n\n"; end  
      def mOP_LO2(data) "    \\item "; end            
      def mCP_LO2(data) ""; end                
      def mOP_OL3(data) "    \\begin{enumerate}\n"; end
      def mCP_OL3(data) "    \\end{enumerate}\n\n"; end  
      def mOP_LO3(data) "      \\item "; end            
      def mCP_LO3(data) ""; end                
        
      def mOP_IMAGE(data)
        out = ""
        data = data[1].dup # file name and caption
        oid = @storage.get_object_id(data[0],:images_orig,@rev)
        data[0] = Wiki::Encoding::escape(data[0])
        out << "\\begin{figure}[htbp]\n"
        unless oid.nil?
          width = @storage.get_object_meta(data[0],"width",:images,@rev)
          out << "  \\begin{center}\n"
          out << "    \\includegraphics[width=#{width.to_f/@miw}\\columnwidth]{Images/#{@storage.subject.gsub(/\~/,"\\string~")}/#{data[0]}}\n" 
          out << "  \\end{center}\n"
        end  
        out << "  \\caption{#{data[1]}}\n" unless data[1] == ""
        out << "  \\label{fig:#{@storage.name}/#{data[0]}}\n"
        out << "\\end{figure}\n\n"
        out
      end
      def mOP_FIGURE(data)
        data = Wiki::Encoding::escape(data)
        "\\ref{fig:#{@storage.name}/#{data}}"
      end

      def mOP_BLOCKQUOTE(data) "\\begin{quote}\n"; end  
      def mCP_BLOCKQUOTE(data) "\n\\end{quote}\n\n"; end  

      def mOP_REF(c,current,tree,data)
        @refs << [data[0],"\\bibitem[xxx]{#{data[0].gsub(/\,/,'')}} #{string(c,current,tree,data[1])}"]
        raise ReDel::TagContentSkipError
      end
      def mOP_CITE(data)
        @cites << data[0]
        ref = Wiki::Encoding::escape(data[0])
        "\\cite#{data[1] == "" ? "" : "[#{data[1]}]"}{#{data[0].gsub(/\,/,'')}}"
      end
      
      def mOP_FORMULA1(data)
        data
      end
      def mPP_FORMULA2(data)
        unless data[1].nil?
          @formula += 1
          @formulas[data[1]] = [@formula,@strings.sfind('formula') + " " + @formula.to_s]
        end
      end
      def mOP_FORMULA2(data)
        "\\begin{equation}\n  #{ReDel::XHTML::unweb(data[0])}#{data[1].nil? ? '' : "\n  \\label{#{data[1]}}"}\n\\end{equation}\n"
      end
      def mOP_FORMULA(data)
        "\\ref{#{data}}"
      end

      def mPP_TABLE(data)
        @tab_count += 1
        @tab_current = "tab:#{@storage.name}/#{data[2].nil? ? @tab_count : data[2][0]}"
        @row_heading[@tab_current] = []
        @cols[@tab_current] = 0
        @rowc = -1
      end
      def mPP_TR(data)
        @rowc += 1
      end
      def mPP_TD(data) 
        @row_heading[@tab_current] ||= []
        @row_heading[@tab_current][@rowc] = true if !@row_heading[@tab_current][@rowc] && data[2]
        @cols[@tab_current] += 1 if @rowc == 0
      end

      def mOP_TABLE(data) 
        @tab_count += 1
        @tab_current = "tab:#{@storage.name}/#{data[2].nil? ? @tab_count : data[2][0]}"
        @rowc = 0
        @colc = 0
        @tab_border = true if data[0]
        out =  "\\begin{table}\n"
        out << "\\begin{center}\n"
        out << "\\begin{tabular}{#{@tab_border ? "|" : ""}#{("l" + (@tab_border ? "|" : "")) * @cols[@tab_current]}}\n"
        out << "\\hline" if @tab_border
        out
      end  
      def mCP_TABLE(c,data) 
        out = "\n\\end{tabular}\n"
        out << "\\end{center}\n"
        unless data[2].nil?
          out << "\\caption{#{data[2][1]}}\n" unless data[2] == ""
          out << "\\label{tab:#{@storage.name}/#{data[2][0]}}\n"
        end  
        out << "\\end{table}\n\n"
        out
      end  
      
      def mOP_TR(data) @colc = 0; "\n" end  
      def mCP_TR(data) 
        out = "\\\\#{@tab_border ? "\n\\hline" : ""}#{@row_heading[@tab_current][@rowc] ? "\n\\hline" : ""}"
        @rowc += 1
        out
      end  
      def mOP_TD(data) 
        "\\cellcolor{CEWebSHeading}" if data[2]
      end
      def mCP_TD(data) 
       @colc += 1
       @colc < @cols[@tab_current] ? " & " : ""
      end  
      
      def mOP_TAB(data)
        data = Wiki::Encoding::escape(data)
        "\\ref{tab:#{@storage.name}/#{data}}"
      end
    end

  end
end
