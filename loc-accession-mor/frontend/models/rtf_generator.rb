require 'rrtf'


class RTFGenerator

  # generate a "Memorandum of Receipt" from an accession
  def self.generate_mor(accession)
    items_extent = accession.extents.find {|e| e['extent_type'] == 'items' && e['portion'] == 'whole'}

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
      if items_extent
        p << "Number of Manuscripts (items):"
        6.times { p.tab }
      end
      p << "Acquired By: "
      p.apply(
        "bold" => false,
      ) do |pp|
        pp << accession.acquisition_type
      end
      if items_extent
        p.line_break
        p.apply("bold" => false) do |pp|
          pp << "#{items_extent['number']} item(s)"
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

    source = accession.linked_agents.find {|la| la['role'] == 'source' && la['is_primary']}
    if source.nil?
      source = accession.linked_agents.find {|la| la['role'] == 'source'}
    end
    if source && source['_resolved']
      name = source['_resolved']['display_name']
      name = %w(prefix rest_of_name primary_name suffix).map {|k| name[k]}.compact.join(' ')
      contact = source['_resolved']['agent_contacts'] ? source['_resolved']['agent_contacts'][0] : nil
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
end
