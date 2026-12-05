module Wiki
  class Parser

    class ORename < ReDel::Output
      def initialize(storage,from,to)
        @storage = storage
        @from = from
        @to = to
      end  

      def mOP_LINK(data)
        data[0] = @to if data[0] == @from 
        "[[" + data[0] + (data[1].nil? ? "" : "|" + data[1])
      end
      def mCP_LINK(data) "]]"; end
    end
  
  end
end
