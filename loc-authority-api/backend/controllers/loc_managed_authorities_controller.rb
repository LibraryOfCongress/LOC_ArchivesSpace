class ArchivesSpaceService < Sinatra::Base
  Endpoint.post("/managed_authorities")
    .description("Update Subjects and Resource-Subject links")
    .params(["request", JSONModel(:managed_authorities_request), "The subjects to create and attach", body: true])
    .permissions([:update_subject_record])
    .returns([200, :updated]) do
    resource_uri = params[:request]["resource"]["ref"]
    resource_id = JSONModel(:resource).id_for(resource_uri)
    resource = Resource[resource_id]
    # destroy all existing subject relationships
    Relationships::ResourceSubject.find_by_participants([resource]).values.flatten.each {|r| r.delete }
    subjects = params[:request]["subjects"].map {|hash| JSONModel(:subject).from_hash(hash) }
    now = Time.now
    opts = {
      :system_mtime => now,
      :user_mtime => now
    }
    subject_uris = []
    Array(subjects).each_with_index do |subject, i|
      subject = Subject.ensure_exists(subject, nil)
      Relationships::ResourceSubject.relate(resource, subject, opts.merge(aspace_relationship_position: i))
      subject_uris << subject.uri
    end
    # destroy all existing agent relationships
    Relationships::ResourceLinkedAgents.find_by_participants([resource]).values.flatten.each {|r| r.delete }
    now = Time.now
    opts = {
      :system_mtime => now,
      :user_mtime => now
    }
    linked_agent_role_enum_id = Enumeration[name: "linked_agent_role"].id
    linked_agent_archival_record_relators_enum_id = Enumeration[name: "linked_agent_archival_record_relators"].id
    agent_uris = params[:request]["agents"].map.with_index {|hash, i|
      agent = JSONModel(hash['agent']['jsonmodel_type'].intern).from_hash(hash['agent'])
      klass = case agent['jsonmodel_type']
              when 'agent_person'
                AgentPerson
              when 'agent_family'
                AgentFamily
              when 'agent_corporate_entity'
                AgentCorporateEntity
              when 'agent_software'
                AgentSoftware
              end
      opts[:role_id] = if hash['role']
                         EnumerationValue[enumeration_id: linked_agent_role_enum_id, value: hash['role']].id
                       else
                         nil
                       end
      opts[:relator_id] = if hash['relator']
                         EnumerationValue[enumeration_id: linked_agent_archival_record_relators_enum_id, value: hash['relator']].id
                       else
                         nil
                       end
      opts[:title] = hash['title']

      agent = klass.ensure_exists(agent, nil)

      Relationships::ResourceLinkedAgents.relate(resource, agent, opts.merge(aspace_relationship_position: i))
      agent.uri
    }

    Resource.filter(id: resource_id).update(system_mtime: now)
    json_response({linked_subject_uris: subject_uris, linked_agent_uris: agent_uris})
  end

end
