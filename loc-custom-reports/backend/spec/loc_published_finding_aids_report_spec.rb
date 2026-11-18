require 'spec_helper'

describe 'LocPublishedFindingAidsReport' do

  before(:all) do
    begin
      enum_id = Enumeration[name: "extent_extent_type"].id
      EnumerationValue.create(enumeration_id: enum_id, value: "item")
      EnumerationValue.create(enumeration_id: enum_id, value: "items")
    rescue
    end
  end

  it "reports publication events and related resource information" do
    resource = create(:json_resource, extents: [
                        build(:json_extent, extent_type: "megabytes"),
                        build(:json_extent,
                              extent_type: "item",
                              portion: "whole",
                              number: "2"
                             ),
                        build(:json_extent,
                              extent_type: "items",
                              portion: "whole",
                              number: "3"
                             )
                      ])

    events = [
      create(:json_event,
             refid: "include1",
             event_type: "publication",
             outcome: "fulfilled",
             timestamp: nil,
             date: build(:json_date,
                         date_type: "single",
                         begin: "2001"),
             linked_records: [{'ref' => resource.uri, 'role' => 'source'}]),
      create(:json_event,
             refid: "exclude1",
             event_type: "publication",
             outcome: "fail",
             date: build(:json_date,
                         date_type: "single",
                         begin: "2001"),
             linked_records: [{'ref' => resource.uri, 'role' => 'source'}]),
      create(:json_event,
             refid: "exclude2",
             event_type: "publication",
             outcome: "fulfilled",
             timestamp: nil,
             date: build(:json_date,
                         date_type: "single",
                         begin: "1900"),
             linked_records: [{'ref' => resource.uri, 'role' => 'source'}]),
      create(:json_event,
             refid: "include2",
             event_type: "publication",
             outcome: "fulfilled",
             timestamp: DateTime.parse("2010-01-01").to_s,
             date: nil,
             linked_records: [{'ref' => resource.uri, 'role' => 'source'}]),
      create(:json_event,
             refid: "exclude3",
             event_type: "publication",
             outcome: "fulfilled",
             timestamp: nil,
             date: build(:json_date,
                         date_type: "range",
                         begin: "1900",
                         end: "1999-12-31"),
             linked_records: [{'ref' => resource.uri, 'role' => 'source'}]),
      create(:json_event,
             refid: "include3",
             event_type: "publication",
             outcome: "fulfilled",
             timestamp: nil,
             date: build(:json_date,
                         date_type: "range",
                         begin: "1900",
                         end: "2000"),
             linked_records: [{'ref' => resource.uri, 'role' => 'source'}]),
      create(:json_event,
             refid: "exclude4",
             event_type: "publication",
             outcome: "fulfilled",
             timestamp: DateTime.parse("1999-01-01").to_s,
             date: nil,
             linked_records: [{'ref' => resource.uri, 'role' => 'source'}]),
      create(:json_event,
             refid: "exclude5",
             event_type: "replication",
             outcome: "fulfilled",
             timestamp: nil,
             date: build(:json_date,
                         date_type: "range",
                         begin: "1900",
                         end: "2000"),
             linked_records: [{'ref' => resource.uri, 'role' => 'source'}]),

    ]


    params = {
      repo_id: $repo_id,
      format: "csv",
      "scope_by_date" => true,
      "from" => "2000-01-01",
      "to" => "2026-01-01"
    }

    report = DB.open do |db|
      LocPublishedFindingAidsReport.new(params, nil, db)
    end
    report_content = report.get_content
    included_events = report_content.map {|r| Event[r[:id]].refid }
    expect(included_events).to eq %w(include1 include2 include3)
    item_counts = report_content.map {|r| r[:items] }
    expect(item_counts.uniq).to eq([5])
    report_dates = report_content.map {|r| r[:date] }
    expect(report_dates).to eq(["2001-01-01", "2010-01-01", "1900-01-01 - 2000-12-31"])

    # now with no date scope
    params = {
      repo_id: $repo_id,
      format: "csv",
      "scope_by_date" => false,
    }

    report = DB.open do |db|
      LocPublishedFindingAidsReport.new(params, nil, db)
    end
    report_content = report.get_content
    included_events = report_content.map {|r| Event[r[:id]].refid }
    expect(included_events).to eq %w(include1 exclude2 include2 exclude3 include3 exclude4)
    item_counts = report_content.map {|r| r[:items] }
    expect(item_counts.uniq).to eq([5])
  end
end
