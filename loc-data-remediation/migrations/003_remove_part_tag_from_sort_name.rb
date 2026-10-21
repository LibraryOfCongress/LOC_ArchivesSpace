require 'db/migrations/utils'


Sequel.migration do

  NAME_TABLES = [:name_person, :name_corporate_entity, :name_family]

  up do

    NAME_TABLES.each do |table|

      self[table].all.each do |row|

        if row[:sort_name] =~ /^<part>(.*)<\/part>$/
          updated_name_value = $1
          puts "Updating Sort Name #{updated_name_value}"
          self[table].where(id: row[:id]).update(sort_name: updated_name_value)
        end
      end
    end
    puts "All done with Data Remediation Migration 3"
  end
end
