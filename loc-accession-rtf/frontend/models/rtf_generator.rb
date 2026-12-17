require 'rrtf'

class RTFGenerator

  # generate a "Memorandum of Receipt" from an accession
  def self.generate_mor(accession)
    extents = accession.extents.select {|e| e['portion'] == 'whole'}

    rtf = RRTF::Document.new(
      "document_properties" => {
        "tab_width" => "0.2in"
      }
    )
    rtf.paragraph(
      "justification" => "CENTER",
      "bold" => true,
    ) do |p|
      p.line_break
      p << "THE LIBRARY OF CONGRESS"
    end
    rtf.paragraph(
      "justification" => "CENTER",
      "bold" => true,
    ) << accession.repository['_resolved']['name'].upcase
    rtf.paragraph(
      "justification" => "CENTER",
      "bold" => true,
      "space_after" => "40pt",
    ) << "MEMORANDUM OF RECEIPT OF MATERIAL"
    rtf.paragraph(
      "justification" => "LEFT",
      "bold" => true,
    ) do |p|
      p << "Description:"
    end
    rtf.paragraph(
      "justification" => "LEFT",
      "space_after" => "20pt",
    ) do |p|
      p.tab
      p << accession.title
      p.line_break
      p.tab
      p.tab
      p << accession.content_description
    end
    rtf.paragraph(
      "justification" => "LEFT",
      "bold" => true,
      "space_after" => "20pt",
    ) do |p|
      if extents
        p << "Number of items:"
        6.times { p.tab }
      end
      p << "Acquired By: "
      p.apply(
        "bold" => false,
      ) do |pp|
        pp << accession.acquisition_type
      end
      if extents
        extents.each do |e|
          type = I18n.t("enumerations.extent_extent_type.#{e['extent_type']}", default: e['extent_type'])
          p.line_break
          p.apply("bold" => false) do |pp|
            pp << "#{e['number']} #{type}"
          end
        end
      end
    end

    if accession.date_received_by_library
      rtf.paragraph(
        "justification" => "LEFT",
        "bold" => true,
        "space_after" => "20pt",
      ) do |p|
        p << "Date Received By Library: "
        p.apply(
          "bold" => false
        ) do |pp|
          pp << accession.date_received_by_library
        end
      end
    end

    if accession.division_acquisition_date
      rtf.paragraph(
        "justification" => "LEFT",
        "bold" => true,
        "space_after" => "20pt",
      ) do |p|
        p << "Division Acquisition Date: "
        p.apply(
          "bold" => false
        ) do |pp|
          pp << accession.division_acquisition_date
        end
      end
    end

    source = accession.linked_agents.find {|la| la['is_primary']}
    if source.nil?
      source = accession.linked_agents.last
    end
    if source && source['_resolved']
      name = source['_resolved']['display_name']
      name = %w(prefix rest_of_name primary_name suffix).map {|k| name[k]}.compact.join(' ')
      contact = (source['_resolved']['agent_contacts'].find {|c|
                   c['is_representative'] }) || \
                (source['_resolved']['agent_contacts'].last)
      rtf.paragraph(
        "justification" => "LEFT",
        "bold" => true,
        "space_after" => "20pt",
      ) do |p|
        p << "Source (name and address): "
        p.line_break
        p.apply(
          "bold" => false
        ) do |pp|
          pp.tab
          pp << name
          if contact
            pp.line_break
            [
              contact['address_1'],
              contact['address_2'],
              contact['address_3'],
              contact['city'],
              contact['region'],
              contact['country'],
              contact['postcode']
            ].compact.each do |line|
              pp.tab
              pp << line
              pp.line_break
            end
          end
        end
      end
    end

    rtf.paragraph(
      "justification" => "LEFT",
      "bold" => true,
      "space_before" => "50pt"
    ) do |p|
      15.times { p.tab }
      p << "Received in Division By"
      p.line_break
      p.line_break
      p.apply(
        "bold" => false
      )
      15.times { p.tab }
      p << "____________________"
    end
    rtf.to_rtf
  end

  def self.process_dates(dates)
    result = []
    dates.each do |date|
      str = ""
      if date['begin']
        str += date['begin']
      end
      if date['end']
        str += " - #{date['end']}"
      end
      result << str if str.length
    end
    result.join("\\\\line ")
  end

  def self.get_item_count(extents)
    extent = extents.find {|e| e['extent_type'].downcase == "items"}
    if extent
      extent['number']
    else
      "none"
    end
  end

  def self.format_extents(extents)
    result = []
    # extents = extents.reject {|e| e['extent_type'].downcase == "items"}
    extents.each do |e|
      type = I18n.t("enumerations.extent_extent_type.#{e['extent_type']}", default: e['extent_type'])
      result << "#{e['number']} #{type} (#{e['portion']})"
    end
    result.join("\\\\line ")
  end

  def self.agent_source(accession)
    if (a = accession.linked_agents.find {|a| a['role'] == 'source'})
      result = [a['_resolved']['title']]
      contact = (a['_resolved']['agent_contacts'].find {|c| c['is_representative'] }) || \
                (a['_resolved']['agent_contacts'].first)
      if contact
        result += %w(name address_1 address_2 city region country post_code).map {|l|
          contact[l]
        }.compact
      end
      result.join("\\\\line ")
    else
      ""
    end
  end

  def self.get_main_agent(accession)
    if (a = accession.linked_agents.find {|a| a['is_primary'] && a['role'] == 'creator'})
      a['_resolved']['title']
    elsif (a = accession.linked_agents.find {|a| a['role'] == 'creator'})
      a['_resolved']['title']
    else
      ""
    end
  end

  # presume this means an agent linked as a subject?
  def self.file_under(accession)
    get_main_agent(accession)
  end

  def self.get_location(accession)
    container_locations = []
    accession.instances.each do |i|
      if i.has_key?("sub_container")
        container_locations += i['sub_container']['top_container']['_resolved']['container_locations']
      end
    end
    container_locations.each do |cl|
      if cl['status'] == 'current'
        return cl['_resolved']['title']
      end
    end
    "None"
  end

  def self.get_collection_number(accession)
    if accession.user_defined
      accession.user_defined['string_1']
    else
      nil
    end
  end

  def self.get_user_defined_string_2(accession)
    if accession.user_defined
      accession.user_defined['string_2']
    else
      nil
    end
  end

  def self.generate_rtf(accession)
    template_file_path = File.join(__dir__, 'RTF_TEMPLATE.rtf')
    content = File.read(template_file_path, encoding: "US-ASCII")
    map = {
      "REPO_NAME" => accession.repository['_resolved']['name'].upcase,
      "ACCESSION_DATE" => accession.accession_date,
      "DATE_RECEIVED_BY_LIBRARY" => accession.date_received_by_library,
      "ACCESSION_ID" => (0..3).map {|i| accession["id_#{i}"]}.compact.join("-"),
      "COLLECTION_NUMBER" => get_collection_number(accession),
      "LINKED_AGENT_TITLE" => get_main_agent(accession),
      "ACCESSION_TITLE" => accession.title,
      "ACCESSION_DATES" => process_dates(accession.dates),
      "ACCESSION_DESCRIPTION" => accession.content_description,
      "ACCESSION_NOTE" => accession.general_note,
      "ACCESSION_ACQUISITION_TYPE" => I18n.t("enumerations.accession_acquisition_type.#{accession.acquisition_type}", default: accession.acquisition_type),
      "ACCESSION_RESOURCE_TYPE" => accession.resource_type,
      "ACCESSION_NEW_OR_ADDITION" => (accession.is_new ? "New" : "Addition"),
      # "ACCESSION_ITEM_COUNT" => get_item_count(accession.extents),
      "ACCESSION_EXTENT" => format_extents(accession.extents),
      "ACCESSION_LOCATION" => get_location(accession),
      "_R" => (accession.access_restrictions ? "[x]" : "[ ]"),
      "_C" => "[ ]",
      "_D" => "[ ]",
      "ACCESSION_SOURCE" => agent_source(accession),
      "ACCESSION_FILE_UNDER" => file_under(accession),
      "CURATORIAL_RESPONSIBILITY" => get_user_defined_string_2(accession),
      "ACCESS_RESTRICTIONS_NOTE" => accession.access_restrictions_note
    }
    map.each do |k, v|
      v = "" if v.nil?
      content.sub!("[#{k}]", v)
    end
    content
  end
end
