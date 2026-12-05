# Please see the LICENSE.GPL file for copyright and distribution information
module Didaktiki
  # Compartments are separate wikis for a person, a group (g1), a team (g1t2), or
  # everybody listed in the configuration.
  class Access
    def initialize(custom,persons,user,compartment) #{{{
      @custom  = custom
      @persons = persons
      @user    = user
      @c       = compartment
      @person  = persons.find('/persons/person').find { |p| p.attributes['id'] == user } if user != ''
    end #}}}

    def name;  @person ? @person.attributes['name'].to_s : ''; end
    def admin?; @person ? @person.attributes['admin'] == 'true' : false; end

    def edit? #{{{
      return compartment?('edit') if @c != ''
      admin? || listed?
    end #}}}

    def compartment?(method='access') #{{{
      return true if @c == ''
      schema = schema() or return false
      return true if admin? || listed?

      group = @person && "g#{@person.attributes['group']}"
      case schema
        when :person;      @user == @c && allowed?(:person) || public?(:person,method)
        when :group;       group == @c && allowed?(:group) || public?(:group,method)
        when :team;        !group.nil? && "#{group}t#{@person.attributes['team']}" == @c && allowed?(:team) || public?(:team,method)
        when :compartment
          node = compartment
          node.find('person/@id').map(&:to_s).include?(@user) || (method == 'access' && node.attributes['type'] == 'public')
      end
    end #}}}

    private

    def schema #{{{
      case @c
        when /\Ag[\d-]+\z/;    :group
        when /\Ag[\d-]+t\d+\z/; :team
        else
          if @persons.find('/persons/person/@id').any? { |x| x.to_s == @c }
            :person
          elsif compartment
            :compartment
          end
      end
    end #}}}
    def compartment; @custom.find('/custom/compartments/compartment').find { |x| x.attributes['name'] == @c }; end

    def allowed?(type); @custom.find("string(/custom/compartments/@#{type})") != 'no'; end
    def public?(type,method); method == 'access' && @custom.find("string(/custom/compartments/@#{type})") == 'public'; end

    # everybody who may edit all pages
    def listed? #{{{
      listed = @custom.find('/custom/edit/person/@id').any? { |x| x.to_s == @user }
      case @custom.find('string(/custom/edit/@restriction)')
        when 'allow'; listed
        when 'deny';  !listed
        else false
      end
    end #}}}
  end
end
