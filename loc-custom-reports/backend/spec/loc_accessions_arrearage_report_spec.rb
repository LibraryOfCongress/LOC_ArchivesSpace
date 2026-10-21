require 'spec_helper'

describe 'LocAccessionsArrearageReport' do

  before(:all) do
    begin
      enum_id = Enumeration[name: "extent_extent_type"].id
      EnumerationValue.create(enumeration_id: enum_id, value: "items")
    rescue
    end
  end

  it "reports accessions, related agents, related resource title and lccn, and item count" do
    resource = create(:json_resource,
                      lccn: "12345")


    accession1 = create(:json_accession,
                        related_resources: [{ref: resource.uri}],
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

    sparse_accession = create(:json_accession, related_resources: [])

    params = {
      repo_id: $repo_id,
      format: "html"
    }

    report = DB.open do |db|
      LocAccessionsArrearageReport.new(params, nil, db)
    end

    content = report.get_content.sort_by {|row| row[:title]}
    expect(content[0][:related_resource_lccns]).to eq("12345")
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
