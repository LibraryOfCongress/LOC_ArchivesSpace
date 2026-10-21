require 'spec_helper'

describe 'LocStrategicAccessionsReport' do

  before(:all) do
    begin
      enum_id = Enumeration[name: "extent_extent_type"].id
      EnumerationValue.create(enumeration_id: enum_id, value: "items")
    rescue
    end
  end

  it "reports accessions and extent counts by type" do
    accession1 = create(:json_accession,
                        acquisition_type: "gift",
                        extents: [
                          build(:json_extent, extent_type: "gigabytes", number: "1"),
                          build(:json_extent, extent_type: "items", number: "1"),
                          build(:json_extent, extent_type: "items", number: "2"),
                          build(:json_extent, extent_type: "cassettes", number: "2")
                        ])
    accession2 = create(:json_accession,
                        extents: [
                          build(:json_extent, extent_type: "gigabytes", number: "1"),
                          build(:json_extent, extent_type: "items", number: "2")
                        ])

    sparse_accession = create(:json_accession, extents: [])

    params = {
      repo_id: $repo_id,
      format: "html"
    }

    report = DB.open do |db|
      LocStrategicAccessionsReport.new(params, nil, db)
    end

    content = report.get_content.sort_by {|row| row[:title]}
    expect(content[0][:items]).to eq 3
    expect(content[1][:items]).to eq 2
    expect(content[0]).not_to have_key(:cassettes)
    # make sure we have consistent keys and values
    expect(content.map {|row|
             row.keys.size
           }.uniq.size).to eq 1
    expect(content.map {|row|
             row.values.size
           }.uniq.size).to eq 1
    # now generate the csv
    generator = ReportGenerator.new(report)
    Tempfile.create('loc_strategic_accessions_spec') do |file|
      generator.generate_csv(file)
      puts file.read
    end

  end
end
