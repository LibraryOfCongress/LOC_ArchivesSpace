{
  :schema => {
    "$schema" => "http://www.archivesspace.org/archivesspace.json",
    "uri" => "/managed_authorities",
    "version" => 1,
    "type" => "object",
    "properties" => {
      "uri" => {"type" => "string", "required" => false},
      "resource" => {
        "type" => "object",
        "subtype" => "ref",
        "properties" => {
          "ref" => {
            "type" => "JSONModel(:resource) uri",
            "ifmissing" => "error"
          }
        }
      },
      "subjects" => {
        "type" => "array",
        "items" => {
          "type" => "JSONModel(:subject) object",
        }
      },
      "agents" => {
        "type" => "array",
        "items" => {
          "type" => "object",
          "properties" => {
            "role" => {
              "type" => "string",
              "dynamic_enum" => "linked_agent_role",
              "default" => "creator",
            },

            # does LOC plan to use terms for linked agents?
            # "terms" => {"type" => "array", "items" => {"type" => "JSONModel(:term) uri_or_object"}},

            "relator" => {
              "type" => "string",
              "dynamic_enum" => "linked_agent_archival_record_relators"
            },

            "title" => {"type" => "string"},

            "agent" => {"type" => ["JSONModel(:agent_corporate_entity) object",
                                   "JSONModel(:agent_family) object",
                                   "JSONModel(:agent_person) object",
                                   "JSONModel(:agent_software) object"],
                        "ifmissing" => "error",
                       },
            "is_primary" => {"type" => "boolean", "default" => false}
          }
        }
      }
    }
  }
}
