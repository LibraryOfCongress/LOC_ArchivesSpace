require 'db/migrations/utils'
require 'digest/sha1'
require 'json'

def calculate_hash(db, table, row)
  foreign_key = :"#{table}_id"
  hash_fields = []

  db[:structured_date_label].filter(foreign_key => row[:id]).each do |date|
    hash_fields << %w(date_type_structured date_label).map {|field|
      date[field.intern] || ' '
    }.join('_')
  end

  db[:agent_contact].filter(foreign_key => row[:id]).each do |contact|
    hash_fields << %w(name salutation_id telephone address_1 address_2 address_3 city region country post_code email email_signature note).map {|field|
      contact[field.intern] || ' '
    }.join('_')
  end

  db[:external_document].filter(foreign_key => row[:id]).each do |doc|
    hash_fields << %w(title location).map {|field|
      doc[field.intern] || ' '
    }.join('_')
  end

  db[:note].filter(foreign_key => row[:id]).each do |note|
    note_json = JSON.parse(note[:notes])
    note_json.delete("publish")
    note_json.delete("persistent_id")
    hash_fields << note_json.to_json.to_s
  end

  name_table = :"#{table.to_s.sub(/agent/, 'name')}"

  name_fields = %w(dates qualifier source_id rules_id)
  name_fields += case name_table
                 when :name_person
                   %w(primary_name title name_order_id prefix rest_of_name suffix fuller_form number)
                 when :name_family
                   %w(family_name prefix qualifier)
                 when :name_corporate_entity
                   %w(primary_name subordinate_name_1 subordinate_name_2 number)
                 when :name_software
                   %w(software_name version manufacturer)
                 end

  db[name_table].filter(foreign_key => row[:id]).each do |name|
    next if name[:authorized] == 0

    hash_fields << name_fields.map {|field|
      name[field.intern] || ' '
    }.join('_')
  end
  puts hash_fields.inspect
  Digest::SHA1.hexdigest(hash_fields.sort.join('-'))
end

Sequel.migration do

  AGENT_TABLES = [:agent_person, :agent_corporate_entity, :agent_family]

  up do

    AGENT_TABLES.each do |table|
      agents_to_reindex = Set.new
      name_table = :"#{table.to_s.sub(/agent/, 'name')}"
      name_field = case name_table
                   when :name_family
                     :family_name
                   else
                     :primary_name
                   end

      self[table].all.each do |agent|
        agent_id = agent[:id]
        agent_sha1 = agent[:agent_sha1]
        recalculate_sha1 = false
        self[name_table].where("#{table}_id": agent_id).each do |name|
          # does the name need to be updated?
          if name[name_field] =~ /^<part>(.*)<\/part>$/
            updated_name_value = $1
            recalculate_sha1 = true
            self[name_table].where(id: name[:id]).update("#{name_field}": updated_name_value)
          end
        end
        if recalculate_sha1
          puts "updating sha1 for #{table} - #{agent_id}"
          digest = calculate_hash(self, table, agent)
          self[table].where(id: agent_id).update(agent_sha1: digest)
        end
      end
    end
  end
end
