require 'spec_helper'

describe 'LocGeneralAccessionInformationReport' do

  before(:all) do
    begin
      enum_id = Enumeration[name: "extent_extent_type"].id
      EnumerationValue.create(enumeration_id: enum_id, value: "items")
    rescue
    end
  end

  it "reports accessions, related agents, related resource, and extent counts by type" do
    resource = create(:json_resource,
                        extents: [
                          build(:json_extent,
                                extent_type: "items",
                                number: "1",
                                portion: "part"),
                          build(:json_extent,
                                extent_type: "gigabytes",
                                number: "1",
                                portion: "whole")
                        ])

    agent1 = create(:json_agent_person,
                    names: [build(:json_name_person, {primary_name: "Beavis"})])
    agent2 = create(:json_agent_person,
                    names: [build(:json_name_person, {primary_name: "B*tthead"})])
    agent3 = create(:json_agent_family,
                    names: [build(:json_name_family, {family_name: "Smith"})])
    agent4 = create(:json_agent_software,
                    names: [build(:json_name_software, {software_name: "ArchivesSpace"})])



    accession1 = create(:json_accession,
                        acquisition_type: "gift",
                        extents: [
                          build(:json_extent, extent_type: "gigabytes", number: "1"),
                          build(:json_extent, extent_type: "items", number: "1"),
                          build(:json_extent, extent_type: "items", number: "2"),
                          build(:json_extent, extent_type: "cassettes", number: "2")
                        ],
                        related_resources: [{ref: resource.uri}],
                        lang_materials: [
                          build(:json_lang_material,
                                language_and_script: build(:json_language_and_script,
                                                           language: "eng",
                                                           script: "Latn")),
                          build(:json_lang_material,
                                language_and_script: build(:json_language_and_script,
                                                           language: "fat",
                                                           script: "Sara")),
                        ],
                        linked_agents: [
                          {
                            role: "creator",
                            ref: agent1.uri
                          },
                          {
                            role: "source",
                            ref: agent2.uri
                          }
                        ])

    accession2 = create(:json_accession,
                        extents: [
                          build(:json_extent,
                                extent_type: "gigabytes",
                                number: "1"),
                          build(:json_extent,
                                extent_type: "items",
                                number: "2")
                        ],
                        lang_materials: [
                          build(:json_lang_material,
                                language_and_script: build(:json_language_and_script,
                                                           language: "eng",
                                                           script: nil)),
                          build(:json_lang_material,
                                language_and_script: build(:json_language_and_script,
                                                           language: "fat",
                                                           script: "Sara"))
                        ],
                        linked_agents: [
                          {
                            role: "creator",
                            ref: agent3.uri
                          },
                          {
                            role: "source",
                            ref: agent4.uri
                          }
                        ])
    sparse_accession = create(:json_accession, extents: [])

    params = {
      repo_id: $repo_id,
      format: "html"
    }

    report = DB.open do |db|
      LocGeneralAccessionInformationReport.new(params, nil, db)
    end

    content = report.get_content.sort_by {|row| row[:title]}
    expect(content[0][:languages]).to eq "English - Latin\nFanti - Sarati"
    expect(content[1][:languages]).to eq "English - None\nFanti - Sarati"
    expect(content[0][:items]).to eq 3
    expect(content[1][:items]).to eq 2
    expect(content[0]).not_to have_key(:cassettes)
    expect(content[0][:names]).to match /Beavis.*\(Creator\)/
    expect(content[0][:names]).to match /B*tthead.*\(Source\)/
    expect(content[1][:names]).to match /Smith.*\(Creator\)/
    expect(content[1][:names]).to match /Unknown.*\(Source\)/
    expect(content[0][:related_resource_titles]).to eq resource.title
    expect(content[0][:related_resource_extents]).to eq "1 Gigabytes"
    expect(content[0][:acquisition_type]).to eq "Gift"
    # make sure we have consistent keys and values
    expect(content.map {|row|
             row.keys.size
           }.uniq.size).to eq 1
    expect(content.map {|row|
             row.values.size
           }.uniq.size).to eq 1
    # now generate the csv
    generator = ReportGenerator.new(report)
    Tempfile.create('loc_general_accession_information_spec') do |file|
      generator.generate_csv(file)
      puts file.read
    end
  end
end
