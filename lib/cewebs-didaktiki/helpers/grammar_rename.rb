module Wiki
  class Parser

    class PRename < ReDel::Grammar
      private
      
      #### Patterns ####
      #### Name of pattern has to be the first parameter to pattern ####
      #### According to the names the methods are selected ####
    
      P_LINK = Pattern.new("P_LINK", /\[\[/, /\]\]/)
    
      #### Grammar ####
      #### ROOT must exist and holds the main first level patterns ####
      #### G + patternname is selected to look nested patterns ####
      #### If G + patternname not exists, [] is assumend ####

      ROOT = [ P_LINK ]

      ### Optional functions called when a pattern occurs (m + patternname) ####
      
      def mP_LINK(ts,ti,te)
        comp = ti.split(/\|/,2)
        @tree.last.data = [comp[0].to_s,comp.length > 1 ? comp[1] : nil]
        "" 
      end
    end

  end
end  
