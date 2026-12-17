class LocGeneralAccessionInformationReport < AbstractReport

  require_relative '../lib/extent_type_map'
  require_relative 'loc_accession_names_subreport'

  include LocExtentTypeMap

  register_report(
    params: [['scope_by_date', 'Boolean', 'Scope records by a date range'],
             ['from', Date, 'The start of report range'],
             ['to', Date, 'The start of report range']]
  )

  def initialize(params, job, db)
    super

    @date_scope = params['scope_by_date']

    if @date_scope
      from = params['from']
      to = params['to']

      raise 'Date range not specified.' if from === '' || to === ''

      @from = DateTime.parse(from).to_time.strftime('%Y-%m-%d %H:%M:%S')
      @to = DateTime.parse(to).to_time.strftime('%Y-%m-%d %H:%M:%S')

      info[:scoped_by_date_range] = "#{@from} & #{@to}"
    end
  end

  def query
    results = db.fetch(query_string)
    ordered_results = []
    results.each do |row|
      ordered_results << ordered_row(row)
    end
    ordered_results
  end

  def ordered_row(row)
    @ordered_row_keys ||= [
      :title,
      :identifier,
      :date_received_by_library,
      :acquisition_type,
      :is_new,
      :languages,
      :related_resource_titles,
      :related_resource_extents
    ]
    ordered_row = {}
    @ordered_row_keys.each do |key|
      ordered_row[key] = nil
    end
    row.each do |k, v|
      ordered_row[k] = v
    end
    ordered_row
  end

  def query_string
    date_condition = if @date_scope
                      "accession_date >
                      #{db.literal(@from.split(' ')[0].gsub('-', ''))}
                      and accession_date <
                      #{db.literal(@to.split(' ')[0].gsub('-', ''))}"
                     else
                      '1=1'
                     end
    portion_enum = Enumeration[name: "extent_portion"]
    whole_portion_id = EnumerationValue[enumeration_id: portion_enum.id, value: "whole"].id

    "select
      accession.id,
      title,
      identifier,
      date_received_by_library,
      acquisition_type_id as acquisition_type,
      is_new,
      lang_records.languages,
      lang_records.scripts,
      resource_titles,
      resource_extents_number,
      resource_extents_extent_type,
      extent_number,
      extent_type,
      string_3
    from accession
      left join
        (select
          accession_id,
          GROUP_CONCAT(language_and_script.language_id SEPARATOR ', ') as languages,
          GROUP_CONCAT(COALESCE(language_and_script.script_id, 0) SEPARATOR ', ') as scripts
          from lang_material left join language_and_script on language_and_script.lang_material_id = lang_material.id
          group by lang_material.accession_id
        ) as lang_records on lang_records.accession_id = accession.id
      left join
        (select
          accession_id,
          GROUP_CONCAT(number SEPARATOR ', ') as extent_number,
          GROUP_CONCAT(extent_type_id SEPARATOR ', ') as extent_type
        from extent group by accession_id) as extent_cnt on extent_cnt.accession_id = accession.id
      left join
         (select
           spawned_rlshp.accession_id,
           GROUP_CONCAT(resource.title SEPARATOR '| ') as resource_titles,
           GROUP_CONCAT(extent.number SEPARATOR ', ') as resource_extents_number,
           GROUP_CONCAT(extent.extent_type_id SEPARATOR ', ') as resource_extents_extent_type
           from spawned_rlshp left join resource on resource.id = spawned_rlshp.resource_id
           join extent on extent.id = (
             select id
             from extent
             where resource_id = resource.id
             and extent.portion_id = #{db.literal(whole_portion_id)}
             order by create_time desc
             limit 1
           )
           group by spawned_rlshp.accession_id
         ) as resource_extents on resource_extents.accession_id = accession.id
      left join
        user_defined on user_defined.accession_id = accession.id
    where repo_id = #{db.literal(@repo_id)} and #{date_condition}"
  end

  def fix_row(row)
    row[:names] = LocAccessionNamesSubreport.new(self, row[:id]).get_content_in_text_format

    ReportUtils.fix_identifier_format(row)
    ReportUtils.fix_boolean_fields(row, [:is_new])
    ReportUtils.get_enum_values(row,
                                [
                                  :acquisition_type,
                                  :extent_type,
                                  :languages,
                                  :scripts,
                                  :resource_extents_extent_type
                                ])
    row[:acquistion_type] = "None" if row[:acquistion_type] =~ /Missing enum value/

    TYPES_OF_INTEREST.each do |type|
      row[type.intern] ||= 0
    end
    extent_types = row[:extent_type] ? row[:extent_type].downcase.split(', ') : []
    extent_numbers = row[:extent_number] ? row[:extent_number].split(', ') : []
    extent_data = extent_types.zip(extent_numbers).map {|tuple|
      if TYPE_MAP.has_key?(tuple[0])
        tuple[0] = TYPE_MAP[tuple[0]]
      end
      tuple
    }.select {|tuple|
      TYPES_OF_INTEREST.include?(tuple[0])
    }
    extent_data.each do |tuple|
      col = tuple[0].intern
      count = tuple[1].to_i
      row[col] += count
    end
    row.delete(:extent_type)
    row.delete(:extent_number)
    # lang records
    if row[:languages]
      languages = row[:languages].split(', ')
      scripts = row[:scripts].split(', ')
      scripts.map! { |script|
        script = "None" if script =~ /Missing enum value/
        script
      }
      lang_data = languages.zip(scripts).map {|tuple|
        "#{tuple[0]} - #{tuple[1]}"
      }.join("\n")
      row[:languages] = lang_data
    end
    row.delete(:scripts)
    row.delete(:id)
    if row[:string_3]
      row[:arrearage_code] = row[:string_3]
    else
      row[:arrearage_code] = nil
    end
    row.delete(:string_3)
    unpack_resource_fields(row)
   end

  def identifier_field
    :accession_number
  end

  # assume a single related resource and a single extent
  def unpack_resource_fields(row)
    row[:resource_titles] ||= ''
    row[:related_resource_titles] = row[:resource_titles].split('| ').first
    row.delete(:resource_titles)
    row[:related_resource_extents] = nil
    extent_number = row[:resource_extents_number] ? row[:resource_extents_number].split(', ').first : nil
    extent_type = row[:resource_extents_extent_type] ? row[:resource_extents_extent_type].split(', ').first : nil
    row.delete(:resource_extents_number)
    row.delete(:resource_extents_extent_type)
    return unless extent_number && extent_type
    row[:related_resource_extents] = "#{extent_number} #{extent_type}"
  end
end
