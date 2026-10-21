require 'db/migrations/utils'
require 'digest/sha1'

Sequel.migration do
  up do
    subjects_to_delete = []
    subjects_to_reindex = Set.new
    terms_to_delete = []
    term_types = {}
    term_type_enum_id = self[:enumeration].where(name: "subject_term_type").first[:id]
    self[:enumeration_value].filter(enumeration_id: term_type_enum_id).each do |ev|
      term_types[ev[:id]] = ev[:value]
    end
    puts term_types
    self[:subject].all.each do |s|
      subject_id = s[:id]
      terms_sha1 = s[:terms_sha1]
      terms_for_digest = []
      self[:subject_term].where(subject_id: subject_id).each do |st|
        term_id = st[:term_id]
        t = self[:term].where(id: term_id).first
        term_type = term_types[t[:term_type_id]]
        # does the term need to be updated?
        if t[:term] =~ /^<part>(.*)<\/part>$/
          updated_term = $1
          # does this term already exist?
          dupe = self[:term].where(term: updated_term).where(term_type_id: t[:term_type_id]).first
          if dupe
            puts "found duplicate for #{updated_term}"
            self[:subject_term].where(term_id: t[:id]).update(term_id: dupe[:id])
            terms_to_delete << t[:id] unless terms_to_delete.include?(t[:id])
          else
            puts "updating #{t[:term]}"
            self[:term].where(id: t[:id]).update(term: updated_term)
          end
          terms_for_digest << [updated_term, term_type]
        else
          terms_for_digest << [t[:term], term_type]
        end
      end
      # now have to de-dupe the subject digest...
      terms_sha1_updated = Digest::SHA1.hexdigest(terms_for_digest.inspect)
      next if terms_sha1_updated == terms_sha1
      puts "proceding to update terms sha1 for #{s[:title]}"
      dupe = self[:subject].filter(Sequel.~(id: s[:id])).filter(terms_sha1: terms_sha1_updated).filter(source_id: s[:source_id]).first
      if dupe
        puts "found a duplicate. Merging #{s[:id]} into #{dupe[:id]}"
        [:subject_agent_subrecord_place_rlshp,
         :subject_agent_subrecord_rlshp,
         :subject_rlshp].each do |r|
          self[r].where(subject_id: s[:id]).update(subject_id: dupe[:id])
        end
        subjects_to_delete << s[:id]
        subjects_to_reindex << dupe[:id]
      else
        subjects_to_reindex << subject_id
        puts "no duplicate found. updating sha1 and title for subject #{s[:id]}"
        new_title = terms_for_digest.map {|t| t[0]}.join(" -- ")
        puts "new title #{new_title}"
        self[:subject].where(id: s[:id]).update(terms_sha1: terms_sha1_updated, title: new_title)
      end
    end
    puts "deleting terms #{terms_to_delete}"
    self[:term].filter(id: terms_to_delete).delete
    puts "deleting subjects #{subjects_to_delete}"
    self[:subject_term].filter(subject_id: subjects_to_delete).delete
    self[:subject].filter(id: subjects_to_delete).delete
    now = Time.now
    subjects_to_delete.each do |sid|
      uri = "/subjects/#{sid}"
      self[:deleted_records].insert(uri: uri, operator: "admin", timestamp: now)
    end
    puts "reindexing subjects #{subjects_to_reindex}"
    self[:subject].filter(id: subjects_to_reindex).update(system_mtime: now)
  end
end
