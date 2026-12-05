require 'open-uri'

class Array
  # Regex Permutation
  def rxpm
    return [self] if size < 2
    perm = []
    each { |e| (self - [e]).rxpm.each { |p| perm << ([e] + p); perm << p } }
    perm.uniq
  end
end

module Wiki
  class Parser

    class Didaktiki < ReDel::Grammar
      private

      # label, border, center permutation
      LBC = /#{['(\[[^:\]]+:[^\]]+\])','(\[border\])','(\[center\])'].rxpm.map{|p|p.join('[\t ]*')}.join('|')}/
      BC = /#{['(\[border\])','(\[center\])'].rxpm.map{|p|p.join('[\t ]*')}.join('|')}/
      # end of a link, its text can contain [brackets]
      LINKEND = /\A(?>[^\[\]\n]+|\[[^\[\]\n]*\])*\K\]|\]/

      #### Patterns ####
      #### Name of pattern has to be the first parameter to pattern ####
      #### According to the names the methods are selected ####
      P_COLUMNS            = Pattern.new("P_COLUMNS",            /@@@[^\n]*(\z|\n([\t ]*\n)*)/,               /^@@@[^-\n]*(\z|\n[\t ]*\n|\n[\t ]*\z|\n(#{BC})[\t ]*(\n[\t ]*\n|\n[\t ]*\z|\z|\n)|\n)/, true)
      P_COLUMN             = Pattern.new("P_COLUMN",             /@@@---[^\n]*(\z|\n([\t ]*\n)*)|\A/,         /^(?=@@@---)|\z/, true)
      P_SECTION1           = Pattern.new("P_SECTION1",           /\=\=\*?[\t ].*?(\z|\n([\t ]*\n)*)|\A/,      /^(?=\=\=\*?[ \t])|^(?=\/\*\*)|^(?=----)|^(?=@@@[^-\n]*(\z|\n([\t ]*\n)*))|\z/, true)
      P_SEPARATOR          = Pattern.new("P_SEPARATOR",          /----[^\n]*/,                                /\n|\z/, true)
      P_TOC                = Pattern.new("P_TOC",                /(\[toc\]|\[table of contents\])/,           /(.*?)(\n|\z)/, true)
      P_EXPORTHTML         = Pattern.new("P_EXPORTHTML",         /\[export-html:/,                            /\](.*?)(\n|\z)/, true)
      P_EXPORTHTMLINDEX    = Pattern.new("P_EXPORTHTMLINDEX",    /\[export-html-index:/,                      /\](.*?)(\n|\z)/, true)
      P_EXPORTHTMLSINDEX   = Pattern.new("P_EXPORTHTMLSINDEX",   /\[export-html-sort-index:/,                 /\](.*?)(\n|\z)/, true)
      P_EXPORTLATEX        = Pattern.new("P_EXPORTLATEX",        /\[export-latex\]/,                          /(.*?)(\n|\z)/, true)
      P_EXPORTLATEXINDEX   = Pattern.new("P_EXPORTLATEXINDEX",   /\[export-latex-index\]/,                    /(.*?)(\n|\z)/, true)
      P_SECTION2           = Pattern.new("P_SECTION2",           /\=\=\=\*?[\t ].*?(\z|\n([\t ]*\n)*)|\A/,    /^(?=\=\=\=\*?[ \t])|\z/i, true)
      P_SECTION3           = Pattern.new("P_SECTION3",           /\=\=\=\=\*?[\t ].*?(\z|\n([\t ]*\n)*)|\A/,  /^(?=\=\=\=\=\*?[ \t])|\z/)
      P_TABLE              = Pattern.new("P_TABLE",              /(?=\|\|)/,                                  /\|\|[\t ]*(\n(#{LBC})[\t ]*(\n[\t ]*\n|\n[\t ]*\z|\z))|\|\|\z|\|\|\n[\t ]*\n(?!\|\|)/, true)
      P_TR                 = Pattern.new("P_TR",                 /(?=\|\|)/,                                  /\|\|[\t ]*\n|\|\|[\t ]?\z|[\t ]?\z/, true)
      P_TD                 = Pattern.new("P_TD",                 /\|\|/,                                      /([\t ]|\n)?(?=\|\|)|\z/)
      P_UNDERLINE          = Pattern.new("P_UNDERLINE",          /___/,                                       /___/)
      P_STRIKEOUT          = Pattern.new("P_STRIKEOUT",          /---/,                                       /---/)
      P_BLOCKQUOTE         = Pattern.new("P_BLOCKQUOTE",         /(>>|&gt;&gt;)[\t ]+/,                       /\n|\z/, true)
      P_IMAGE              = Pattern.new("P_IMAGE",              /\[image(-border)?(-left|-float-right|-float-left)?:/, /\](.*?)(\n|\z)/, true)
      P_APPLET             = Pattern.new("P_APPLET",             /\[applet:/,                                 /\](.*?)(\n|\z)/, true)
      P_FIGURE             = Pattern.new("P_FIGURE",             /\[fig(ure)?:/,                              /\]/)
      P_TAB                = Pattern.new("P_TAB",                /\[tab(le)?:/,                               /\]/)
      P_CITE               = Pattern.new("P_CITE",               /\[cite:/,                                   /\]/)
      P_FORMULA            = Pattern.new("P_FORMULA",            /\[formula:/,                                /\]/)
      P_FORMULA1           = Pattern.new("P_FORMULA1",           /\$/,                                        /\$/)
      P_FORMULA2           = Pattern.new("P_FORMULA2",           /\\\[([^:\\]+:)?/,                           /\\\](.*?)(\n|\z)/, true)
      P_GRAPH              = Pattern.new("P_GRAPH",              /\[graph:/,                                  /\]/)
      P_DIGRAPH            = Pattern.new("P_DIGRAPH",            /digraph[ \t]+(dot|neato|fdp|twopi|circo)[ \t]+\w+[ \t]*\{/, /^\}[ \t]*(\n|\z)/, true)
      P_CODE               = Pattern.new("P_CODE",               / /,                                         /\n(?! )|\z/,true)
      P_CHARS              = Pattern.new("P_CHARS",              /___|\.\.\.|---|--|<->|<=>|<-'|->|<-|=>|<=|&lt;-&gt;|&lt;=&gt;|&lt;-'|&lt;-&apos;|-&gt;|&lt;-|=&gt;|&lt;=/, //)
      P_P                  = Pattern.new("P_P",                  //,                                          /\n|\z/, true)
      P_COMMENT            = Pattern.new("P_COMMENT",            /!!/,                                        /!!/)
      P_EM                 = Pattern.new("P_EM",                 /''/,                                        /''/)
      P_LINK               = Pattern.new("P_LINK",               /\[\[/,                                      /\]\]/)
      P_LINK_CEWEBS        = Pattern.new("P_LINK_CEWEBS",        /\[CEWebS:\/\/|\[cewebs:\/\//,               LINKEND)
      P_LINK_MAIL          = Pattern.new("P_LINK_MAIL",          /\[mailto:/,                                 LINKEND)
      P_LINK_WEB           = Pattern.new("P_LINK_WEB",           /\[(http|https|ftp):\/\//,                   LINKEND)
      P_FILE               = Pattern.new("P_FILE",               /\[file:/,                                   LINKEND)
      P_STRONG             = Pattern.new("P_STRONG",             /'''/,                                       /'''/)
      P_TT                 = Pattern.new("P_TT",                 /%%/,                                        /%%/)
      P_RAWHIDE            = Pattern.new("P_RAWHIDE",            /\/\*\*/,                                    /\*\*\/|\z/)
      P_RAWHIDELINE        = Pattern.new("P_RAWHIDELINE",        /\/\//,                                      /\n|\z/,true)
      P_RAWHIDEBLOCK       = Pattern.new("P_RAWHIDEBLOCK",       /\/\*\*/,                                    /\*\*\/|\z/,true)
      P_RAW                = Pattern.new("P_RAW",                /\/\*/,                                      /\*\//)
      P_REF                = Pattern.new("P_REF",                /\[ref:[^\]]+\][ \t]+/,                      /\n|\z/, true)
      P_UL1                = Pattern.new("P_UL1",                /(?=\*[\t ]+)/,                              /\n[\t ]*\n(?=[^*])|\z|\n~ |\n(?=\#[ \t]+)|\n(?=;)|\n(?= )|\n(?=\[ref:)|\n(?=\[applet:)|\n(?=\[image:)|\n(?=\\\[)|\n(?=\[toc\])|\n(?=\[table of contents\])|\n(?=>>)|\n(?=\|)|\n(?=digraph)/, true)
      P_LU1                = Pattern.new("P_LU1",                /\*[\t ]+/,                                  /\n(?=\*[\t ])|\z/, true)
      P_UL2                = Pattern.new("P_UL2",                /(?=\*\*[\t ]+)/,                            /\*\*\n|\n~ |\z/, true)
      P_LU2                = Pattern.new("P_LU2",                /\*\*[\t ]+/,                                /\n(?=\*\*[\t ])|\z/, true)
      P_UL3                = Pattern.new("P_UL3",                /(?=\*\*\*[\t ]+)/,                          /\*\*\*\n|\n~ |\z/, true)
      P_LU3                = Pattern.new("P_LU3",                /\*\*\*[\t ]+/,                              /\n(?=\*\*\*[\t ])|\z/, true)
      P_COUNTER            = Pattern.new("P_COUNTER",            /#[ \t]*counter:[\t ]*\d+/,                  /(.*?)(\n|\z)/, true)
      P_REVERSE            = Pattern.new("P_REVERSE",            /#[ \t]*counter:[\t ]*(reverse|normal)/,     /(.*?)(\n|\z)/, true)
      P_OL1                = Pattern.new("P_OL1",                /(?=\#[\t ]+)/,                              /\n[\t ]*\n(?=[^#])|\z|\n(?=\*[ \t]+)|\n(?=;)|\n(?= )|\n(?=\[ref:)|\n(?=\[applet:)|\n(?=\[image:)|\n(?=\\\[)|\n(?=\[toc\])|\n(?=\[table of contents\])|\n(?=>>)|\n(?=\|)|\n(?=digraph)/, true)
      P_LO1                = Pattern.new("P_LO1",                /\#[\t ]+/,                                  /\n(?=\#[\t ])|\z/, true)
      P_OL2                = Pattern.new("P_OL2",                /(?=\#\#[\t ]+)/,                            /\#\#\n|\z/, true)
      P_LO2                = Pattern.new("P_LO2",                /\#\#[\t ]+/,                                /\n(?=\#\#[\t ])|\z/, true)
      P_OL3                = Pattern.new("P_OL3",                /(?=\#\#\#[\t ]+)/,                          /\#\#\#\n|\z/, true)
      P_LO3                = Pattern.new("P_LO3",                /\#\#\#[\t ]+/,                              /\n(?=\#\#\#[\t ])|\z/, true)
      P_DL                 = Pattern.new("P_DL",                 /(?=;[ \t]*[^:]+:)/,                         /\n[\t ]*\n|\z|\n(?= )/, true)
      P_LD                 = Pattern.new("P_LD",                 /;[ \t]*[^:]+:/,                             /\z|\n(?=;)/, true)
      P_PINCLUDE           = Pattern.new("P_PINCLUDE",           /\[include:[\w-]+,[\w-]+/,                   /\](.*?)(\n|\z)/, true)
      P_INCLUDE            = Pattern.new("P_INCLUDE",            /\[include:[\w-]+,[\w-]+/,                   /\]/)
      P_STREAM             = Pattern.new("P_STREAM",             /\[stream:/,                                 /\]/)
      P_ABBR               = Pattern.new("P_ABBR",               /\[abbr:/,                                   LINKEND)
      P_COMPARTMENT        = Pattern.new("P_COMPARTMENT",        /\[compartment:/,                            LINKEND)
      P_USER_COMPARTMENTS  = Pattern.new("P_USER_COMPARTMENTS",  /\[user-compartments(:g[\d-]+)?\]/,          /(.*?)(\n|\z)/, true)
      P_TEAM_COMPARTMENTS  = Pattern.new("P_TEAM_COMPARTMENTS",  /\[team-compartments(:g[\d-]+)?\]/,          /(.*?)(\n|\z)/, true)
      P_GROUP_COMPARTMENTS = Pattern.new("P_GROUP_COMPARTMENTS", /\[group-compartments\]/,                    /(.*?)(\n|\z)/, true)
    
      #### Grammar ####
      #### ROOT must exist and holds the main first level patterns ####
      #### G + patternname is selected to look nested patterns ####
      #### If G + patternname not exists, [] is assumend ####

      ROOT           = [ P_RAWHIDEBLOCK, P_SEPARATOR, P_COLUMNS, P_SECTION1 ]
      GP_SECTION1    = [ P_SECTION2 ] 
      GP_SECTION2    = [ P_SECTION3 ]
      GP_SECTION3    = [ P_RAWHIDEBLOCK, P_RAWHIDELINE, P_EXPORTHTML, P_EXPORTLATEX, P_EXPORTHTMLINDEX, P_EXPORTHTMLSINDEX, P_EXPORTLATEXINDEX, P_TOC, P_REF, P_FORMULA2, P_DIGRAPH, P_BLOCKQUOTE, P_UL1, P_COUNTER, P_REVERSE, P_OL1, P_DL, P_PINCLUDE, P_CODE, P_USER_COMPARTMENTS, P_TEAM_COMPARTMENTS, P_GROUP_COMPARTMENTS, P_IMAGE, P_APPLET, P_TABLE, P_P ]
      GP_COLUMNS     = [ P_COLUMN ]
      GP_COLUMN      = [ P_RAWHIDEBLOCK, P_SECTION1 ]
      GP_TABLE       = [ P_TR ]
      GP_TR          = [ P_TD ]
      GP_UL1         = [ P_LU1 ]
      GP_UL2         = [ P_LU2 ]
      GP_UL3         = [ P_LU3 ]
      GP_OL1         = [ P_LO1 ]
      GP_OL2         = [ P_LO2 ]
      GP_OL3         = [ P_LO3 ]
      GP_DL          = [ P_LD ]
      GP_LD          = [          P_RAWHIDE, P_RAW, P_UL1, P_OL1, P_P, P_STRONG, P_TT, P_UNDERLINE, P_STRIKEOUT, P_EM, P_COMMENT, P_CITE, P_GRAPH, P_FORMULA, P_FORMULA1, P_FILE, P_FIGURE, P_TAB, P_LINK, P_CHARS, P_COMPARTMENT, P_INCLUDE, P_STREAM, P_ABBR, P_LINK_WEB, P_LINK_MAIL, P_LINK_CEWEBS ]
      GP_LU1         = [          P_RAWHIDE, P_RAW, P_UL2, P_OL2, P_P, P_STRONG, P_TT, P_UNDERLINE, P_STRIKEOUT, P_EM, P_COMMENT, P_CITE, P_GRAPH, P_FORMULA, P_FORMULA1, P_FILE, P_FIGURE, P_TAB, P_LINK, P_CHARS, P_COMPARTMENT, P_INCLUDE, P_STREAM, P_ABBR, P_LINK_WEB, P_LINK_MAIL, P_LINK_CEWEBS ]
      GP_LU2         = [          P_RAWHIDE, P_RAW, P_UL3, P_OL3, P_P, P_STRONG, P_TT, P_UNDERLINE, P_STRIKEOUT, P_EM, P_COMMENT, P_CITE, P_GRAPH, P_FORMULA, P_FORMULA1, P_FILE, P_FIGURE, P_TAB, P_LINK, P_CHARS, P_COMPARTMENT, P_INCLUDE, P_STREAM, P_ABBR, P_LINK_WEB, P_LINK_MAIL, P_LINK_CEWEBS ]
      GP_LU3         = [          P_RAWHIDE, P_RAW,               P_P, P_STRONG, P_TT, P_UNDERLINE, P_STRIKEOUT, P_EM, P_COMMENT, P_CITE, P_GRAPH, P_FORMULA, P_FORMULA1, P_FILE, P_FIGURE, P_TAB, P_LINK, P_CHARS, P_COMPARTMENT, P_INCLUDE, P_STREAM, P_ABBR, P_LINK_WEB, P_LINK_MAIL, P_LINK_CEWEBS ]
      GP_LO1         = [          P_RAWHIDE, P_RAW, P_UL2, P_OL2, P_P, P_STRONG, P_TT, P_UNDERLINE, P_STRIKEOUT, P_EM, P_COMMENT, P_CITE, P_GRAPH, P_FORMULA, P_FORMULA1, P_FILE, P_FIGURE, P_TAB, P_LINK, P_CHARS, P_COMPARTMENT, P_INCLUDE, P_STREAM, P_ABBR, P_LINK_WEB, P_LINK_MAIL, P_LINK_CEWEBS ]
      GP_LO2         = [          P_RAWHIDE, P_RAW, P_UL3, P_OL3, P_P, P_STRONG, P_TT, P_UNDERLINE, P_STRIKEOUT, P_EM, P_COMMENT, P_CITE, P_GRAPH, P_FORMULA, P_FORMULA1, P_FILE, P_FIGURE, P_TAB, P_LINK, P_CHARS, P_COMPARTMENT, P_INCLUDE, P_STREAM, P_ABBR, P_LINK_WEB, P_LINK_MAIL, P_LINK_CEWEBS ]
      GP_LO3         = [          P_RAWHIDE, P_RAW,               P_P, P_STRONG, P_TT, P_UNDERLINE, P_STRIKEOUT, P_EM, P_COMMENT, P_CITE, P_GRAPH, P_FORMULA, P_FORMULA1, P_FILE, P_FIGURE, P_TAB, P_LINK, P_CHARS, P_COMPARTMENT, P_INCLUDE, P_STREAM, P_ABBR, P_LINK_WEB, P_LINK_MAIL, P_LINK_CEWEBS ]
      GP_TD          = [ P_IMAGE, P_RAWHIDE, P_RAW, P_UL1, P_OL1, P_P, P_STRONG, P_TT, P_UNDERLINE, P_STRIKEOUT, P_EM, P_COMMENT, P_CITE, P_GRAPH, P_FORMULA, P_FORMULA1, P_FILE, P_FIGURE, P_TAB, P_LINK, P_CHARS, P_COMPARTMENT, P_INCLUDE, P_STREAM, P_ABBR, P_LINK_WEB, P_LINK_MAIL, P_LINK_CEWEBS ]
      GP_P           = [          P_RAWHIDE, P_RAW,                    P_STRONG, P_TT, P_UNDERLINE, P_STRIKEOUT, P_EM, P_COMMENT, P_CITE, P_GRAPH, P_FORMULA, P_FORMULA1, P_FILE, P_FIGURE, P_TAB, P_LINK, P_CHARS, P_COMPARTMENT, P_INCLUDE, P_STREAM, P_ABBR, P_LINK_WEB, P_LINK_MAIL, P_LINK_CEWEBS ]
      GP_BLOCKQUOTE  = [          P_RAWHIDE, P_RAW, P_UL1, P_UL1,      P_STRONG, P_TT, P_UNDERLINE, P_STRIKEOUT, P_EM, P_COMMENT, P_CITE, P_GRAPH, P_FORMULA, P_FORMULA1, P_FILE, P_FIGURE, P_TAB, P_LINK, P_CHARS, P_COMPARTMENT, P_INCLUDE, P_STREAM, P_ABBR, P_LINK_WEB, P_LINK_MAIL, P_LINK_CEWEBS ]
      GP_STRONG      = [          P_RAWHIDE, P_RAW,                              P_TT, P_UNDERLINE, P_STRIKEOUT, P_EM, P_COMMENT, P_CITE, P_GRAPH, P_FORMULA, P_FORMULA1, P_FILE, P_FIGURE, P_TAB, P_LINK, P_CHARS, P_COMPARTMENT, P_INCLUDE, P_STREAM, P_ABBR, P_LINK_WEB, P_LINK_MAIL, P_LINK_CEWEBS ]
      GP_TT          = [          P_RAWHIDE, P_RAW,                    P_STRONG,       P_UNDERLINE, P_STRIKEOUT, P_EM, P_COMMENT, P_CITE, P_GRAPH, P_FORMULA, P_FORMULA1, P_FILE, P_FIGURE, P_TAB, P_LINK, P_CHARS, P_COMPARTMENT, P_INCLUDE, P_STREAM, P_ABBR, P_LINK_WEB, P_LINK_MAIL, P_LINK_CEWEBS ]
      GP_UNDERLINE   = [          P_RAWHIDE, P_RAW,                    P_STRONG, P_TT,              P_STRIKEOUT, P_EM, P_COMMENT, P_CITE, P_GRAPH, P_FORMULA, P_FORMULA1, P_FILE, P_FIGURE, P_TAB, P_LINK, P_CHARS, P_COMPARTMENT, P_INCLUDE, P_STREAM, P_ABBR, P_LINK_WEB, P_LINK_MAIL, P_LINK_CEWEBS ]
      GP_STRIKEOUT   = [          P_RAWHIDE, P_RAW,                    P_STRONG, P_TT, P_UNDERLINE,              P_EM, P_COMMENT, P_CITE, P_GRAPH, P_FORMULA, P_FORMULA1, P_FILE, P_FIGURE, P_TAB, P_LINK, P_CHARS, P_COMPARTMENT, P_INCLUDE, P_STREAM, P_ABBR, P_LINK_WEB, P_LINK_MAIL, P_LINK_CEWEBS ] 
      GP_EM          = [          P_RAWHIDE, P_RAW,                    P_STRONG, P_TT, P_UNDERLINE, P_STRIKEOUT,       P_COMMENT, P_CITE, P_GRAPH, P_FORMULA, P_FORMULA1, P_FILE, P_FIGURE, P_TAB, P_LINK, P_CHARS, P_COMPARTMENT, P_INCLUDE, P_STREAM, P_ABBR, P_LINK_WEB, P_LINK_MAIL, P_LINK_CEWEBS ]
      GP_COMMENT     = [          P_RAWHIDE, P_RAW,                    P_STRONG, P_TT, P_UNDERLINE, P_STRIKEOUT, P_EM,            P_CITE, P_GRAPH, P_FORMULA, P_FORMULA1, P_FILE, P_FIGURE, P_TAB, P_LINK, P_CHARS, P_COMPARTMENT, P_INCLUDE, P_STREAM, P_ABBR, P_LINK_WEB, P_LINK_MAIL, P_LINK_CEWEBS ]
      GP_REF         = [                                               P_STRONG, P_TT, P_UNDERLINE, P_STRIKEOUT, P_EM,                                                    P_FILE,                  P_LINK, P_CHARS, P_COMPARTMENT, P_INCLUDE, P_STREAM, P_ABBR, P_LINK_WEB, P_LINK_MAIL, P_LINK_CEWEBS ]

      ### Optional functions called when a pattern occurs (m + patternname) ####
      
      def mP_LINK(ts,ti,te)
        comp = ti.split(/\|/,2)
        t = comp[0].to_s.split(/#/,2)
        @tree.last.data = Array.new
        raise ReDel::TagError if t[0].nil?
        @tree.last.data[0] = t[0]
        @tree.last.data[1] = (t.length > 1 ? t[1] : "")
        comp.length > 1 ? comp[1] : t[0]
      end
      def LINK(ts,ti,te)
        comp = ti.split(/\|/,2)
        @tree.last.data = comp[0]
        comp.length > 1 ? comp[1] : comp[0]
      end
      def mP_LINK_MAIL(ts,ti,te)
        LINK(ts,ti,te)
      end
      def mP_COUNTER(ts,ti,te)
        ts =~ /(\d+)/
        @tree.last.data = $1
        ""
      end
      def mP_REVERSE(ts,ti,te)
        @tree.last.data = (ts =~ /reverse/)
        ""
      end
      def mP_LINK_WEB(ts,ti,te)
        LINK(ts,ts[1..-1] + ti,te)
      end
      def mP_LINK_CEWEBS(ts,ti,te)
        inner = ts[1..-1] + ti
        inner.gsub!(/cewebs:\/\//,'CEWebS://')
        raise ReDel::TagError unless inner =~ /\|/
        LINK(ts,inner,te)
      end
      def mP_UL1(ts,ti,te)
        ti.chomp("\n")
      end
      def mP_OL1(ts,ti,te)
        mP_UL1(ts,ti,te)
      end
      def mP_FIGURE(ts,ti,te)
        raise ReDel::TagError if ti =~ /\|/
        @tree.last.data = ti
        ""
      end
      def mP_PICTURE(ts,ti,te)
        comp = ti.split(/\|/,2)
        @tree.last.data[1] = comp.length > 1 ? comp : [comp[0],""]
        ""
      end
      def mP_IMAGE(ts,ti,te)
        @tree.last.data = [nil,nil,false]
        ts =~ /(left|float-left|float-right)/
        @tree.last.data[0] = $1
        comp = ti.split(/\|/,2)
        @tree.last.data[1] = comp.length > 1 ? comp : [comp[0],""]
        ts =~ /(-border)/
        @tree.last.data[2] = $1.nil? ? false : true
        ""
      end
      def mP_CITE(ts,ti,te)
        comp = ti.split(/\|/,2)
        @tree.last.data = comp.length > 1 ? [comp[0], comp[1]] : [comp[0],""]
        ""
      end  
      def mP_APPLET(ts,ti,te)
        mP_IMAGE(ts,ti,te)
      end
      def mP_FORMULA(ts,ti,te)
        mP_FIGURE(ts,ti,te)
      end
      def mP_GRAPH(ts,ti,te)
        mP_FIGURE(ts,ti,te)
      end
      def mP_FORMULA1(ts,ti,te)
        @tree.last.data = ts+ti+te
        ""
      end  
      def mP_FORMULA2(ts,ti,te)
        @tree.last.data = [ti,ts =~ /\[([^:]+):/ ? $1 : nil]
        ""
      end  
      def mP_DIGRAPH(ts,ti,te)
        @tree.last.data = ["dot",""]
        ts =~ /digraph[ \t]+(dot|neato|fdp|twopi|circo)[ \t]+(\w+)/
        @tree.last.data[0] = $1
        @tree.last.data[1] = $2
        @tree.last.data[2] = "digraph #{$2} {#{ReDel::XHTML::unweb(ti)}#{te}"
        ""
      end  
      def mP_REF(ts,ti,te)
        @tree.last.data = [ts.scan(/\[ref:([^\]]+)\]/)[0][0],ti]
        ti
      end
      def mP_FILE(ts,ti,te)
        LINK(ts,ti,te)
      end
      def mP_STREAM(ts,ti,te)
        LINK(ts,ti,te)
        ""
      end
      # [abbr:VSM|Value Stream Mapping]: shows VSM, explains it on hover
      def mP_ABBR(ts,ti,te)
        comp = ti.split(/\|/,2)
        raise ReDel::TagError if comp.length < 2
        @tree.last.data = comp[1]
        comp[0]
      end
      def mP_COMPARTMENT(ts,ti,te)
        LINK(ts,ti,te)
      end
      def mP_INCLUDE(ts,ti,te)
        comp = ts.sub(/\[include:/,'').split(/,/,2)
        @tree.last.data = {:service=>comp[0],:command=>comp[1],:parameters=>ti.sub(/,/,'').split(/&amp;|&/).map{|e|"CEWebS_" + e}.join("&")}
        ""
      end
      def mP_PINCLUDE(ts,ti,te)
        mP_INCLUDE(ts,ti,te)
      end
      def mP_SEPARATOR(ts,ti,te) ""; end

      def mP_COLUMNS(ts,ti,te) 
        @tree.last.data = [false,false]
        @tree.last.data[0] = !(te =~ /\[border\]/).nil?
        @tree.last.data[1] = !(te =~ /\[center\]/).nil?
        ti.strip
      end
      def mP_COLUMN(ts,ti,te)
        ti.strip
      end

      def mP_SECTION1(ts,ti,te)
        h = ts[3..-1]
        if h.class == String
          @tree.last.data = Array.new
          @tree.last.data[0] = ts[2] == '*'
          @tree.last.data[1] = h.strip
        else
          @tree.last.data = nil
        end  
        ti
      end
      def mP_SECTION2(ts,ti,te) 
        h = ts[4..-1]
        if h.class == String
          @tree.last.data = Array.new
          @tree.last.data[0] = ts[3] == '*'
          @tree.last.data[1] = h.strip
        else
          @tree.last.data = nil
        end  
        ti
      end
      def mP_SECTION3(ts,ti,te) 
        h = ts[5..-1]
        if h.class == String
          @tree.last.data = Array.new
          @tree.last.data[0] = ts[4] == '*'
          @tree.last.data[1] = h.strip
        else
          @tree.last.data = nil
        end  
        ti
      end
      def mP_LD(ts,ti,te)
        h = ts[1..-2]
        @tree.last.data = h.strip
        ti.strip
      end
      def mP_P(ts,ti,te)
        @tree.last.data = 1
        if ts + ti + te == ""
          raise ReDel::TagSkipError
        end  
        if ti.empty? && @tree.length > 1 && @tree[-2].class == ReDel::CloseTag && @tree[-2].type == "P_P"
          @tree[@tree[-2].open].data += 1
          raise ReDel::TagSkipError
        end
        ti
      end
      def mP_CODE(ts,ti,te)
        # the space of the first line is already consumed by the pattern (ts)
        temp = ti.gsub(/\n /,"\n")
        @tree.last.data = { :language => "", :label => "", :caption => "", :data => "" }
        temp.gsub!(/^\[language:([^\]]+)\][ \t]*\n/) do |m|
          @tree.last.data[:language] = $1
          ""
        end
        temp.gsub!(/^\[caption:([^\]]+)\][ \t]*\n/) do |m|
          @tree.last.data[:caption] = $1
          ""
        end
        temp.gsub!(/^\[label:([^\]]+)\][ \t]*\n/) do |m|
          comp = $1.split(/\|/,2)
          @tree.last.data[:label] = comp[0]
          @tree.last.data[:caption] = comp.length > 1 ? comp[1] : ""
          ""
        end
        temp.gsub!(/^\[((http|https|ftp):\/\/[^\]]+)\]/) do |m|
          ReDel::XHTML::web(URI.parse($1).open.read) rescue ""
        end
        @tree.last.data[:data] = temp
        ""
      end

      def mP_TAB(ts,ti,te)
        mP_FIGURE(ts,ti,te)
      end
      def mP_TABLE(ts,ti,te)
        @tree.last.data = [false,nil]
        @tree.last.data[0] = !(te =~ /\[border\]/).nil?
        @tree.last.data[1] = !(te =~ /\[center\]/).nil?
        @tree.last.data[2] = te =~ /\[([^:\]]+):([^\]]+)\]/ ? [$1,$2] : nil
        ti
      end
      def mP_TD(ts,ti,te)
        @tree.last.data = [{},'',false]
        ti.sub(/^([-_crlmh\dIUGBNCABCDEFBOTLBRXLMNWVS]*)([\t ]*\n|[\t ]|$)/) do
          props = $1
          props.gsub!(/c(\d+)/) { @tree.last.data[0][:colspan] = $1; ""}
          props.gsub!(/r(\d+)/) { @tree.last.data[0][:rowspan] = $1; ""}
          props.gsub!(/l/)     { @tree.last.data[1] += " align-left"; ""}
          props.gsub!(/r/)     { @tree.last.data[1] += " align-right"; ""}
          props.gsub!(/c/)     { @tree.last.data[1] += " align-horizontal-center"; ""}
          props.gsub!(/m/)     { @tree.last.data[1] += " align-vertical-center"; ""}
          props.gsub!(/h/)     { @tree.last.data[2]  = true; ""}
          props.gsub!(/I/)     { @tree.last.data[1] += " important"; ""}        # Important
          props.gsub!(/U/)     { @tree.last.data[1] += " urgent"; ""}           # Urgent
          props.gsub!(/BO/)    { @tree.last.data[1] += " border-dark"; ""}
          props.gsub!(/BT/)    { @tree.last.data[1] += " border-dark-top"; ""}
          props.gsub!(/BB/)    { @tree.last.data[1] += " border-dark-bottom"; ""}
          props.gsub!(/BL/)    { @tree.last.data[1] += " border-dark-left"; ""}
          props.gsub!(/BR/)    { @tree.last.data[1] += " border-dark-right"; ""}
          props.gsub!(/DA/)    { @tree.last.data[1] += " border-dashed"; ""}
          props.gsub!(/DT/)    { @tree.last.data[1] += " border-dashed-top"; ""}
          props.gsub!(/DB/)    { @tree.last.data[1] += " border-dashed-bottom"; ""}
          props.gsub!(/DL/)    { @tree.last.data[1] += " border-dashed-left"; ""}
          props.gsub!(/DR/)    { @tree.last.data[1] += " border-dashed-right"; ""}
          props.gsub!(/CA/)    { @tree.last.data[1] += " important";        ""}
          props.gsub!(/CB/)    { @tree.last.data[1] += " background-baseD"; ""}
          props.gsub!(/CC/)    { @tree.last.data[1] += " background-baseF"; ""}
          props.gsub!(/CD/)    { @tree.last.data[1] += " background-baseG"; ""}
          props.gsub!(/CE/)    { @tree.last.data[1] += " background-baseH"; ""}
          props.gsub!(/CF/)    { @tree.last.data[1] += " background-baseI"; ""}
          props.gsub!(/VT/)    { @tree.last.data[1] += " align-top"; ""}
          props.gsub!(/VB/)    { @tree.last.data[1] += " align-bottom"; ""}
          props.gsub!(/VC/)    { @tree.last.data[1] += " align-vertical-center"; ""}
          props.gsub!(/V_/)    { @tree.last.data[1] += " align-vertical-baseline"; ""}
          props.gsub!(/NW/)    { @tree.last.data[1] += " nowrap"; ""}
          props.gsub!(/XXL/)   { @tree.last.data[1] += " size-xxl"; ""}
          props.gsub!(/XL/)    { @tree.last.data[1] += " size-xl"; ""}
          props.gsub!(/L/)     { @tree.last.data[1] += " size-l"; ""}
          props.gsub!(/M/)     { @tree.last.data[1] += " size-m"; ""}
          props.gsub!(/XS/)    { @tree.last.data[1] += " size-xs"; ""}
          props.gsub!(/S/)     { @tree.last.data[1] += " size-s"; ""}
          props.gsub!(/M/)     { @tree.last.data[1] += " background-baseI"; ""}
          props.gsub!(/B/)     { @tree.last.data[1] += " background-baseA"; ""} # Bad
          props.gsub!(/G/)     { @tree.last.data[1] += " background-baseB"; ""} # Good
          props.gsub!(/N/)     { @tree.last.data[1] += " background-baseC"; ""} # Neutral
          @tree.last.data.map!{ |d| d.class == String ? d.strip : d }
          ""
        end
      end

      def mP_EXPORTHTML(ts,ti,te) 
        @tree.last.data = ti
        ""
      end 
      def mP_EXPORTHTMLINDEX(ts,ti,te) 
        @tree.last.data = ti
        ""
      end 
      def mP_EXPORTHTMLSINDEX(ts,ti,te) 
        @tree.last.data = ti
        ""
      end 
      def mP_EXPORTLATEX(ts,ti,te) ""; end 
      def mP_EXPORTLATEXINDEX(ts,ti,te) ""; end 

      def mP_TOC(ts,ti,te) ""; end 
      def mP_TEAM_COMPARTMENTS(ts,ti,te) 
        @tree.last.data = (ts =~ /:g([\d\-]+)/) ? $1 : nil
        "";
      end 
      def mP_USER_COMPARTMENTS(ts,ti,te) 
        mP_TEAM_COMPARTMENTS(ts,ti,te)
      end 
      def mP_GROUP_COMPARTMENTS(ts,ti,te) ""; end 

      def mP_CHARS(ts,ti,te)
        @tree.last.data = ts
        "";
      end  
    end  

  end
end  
