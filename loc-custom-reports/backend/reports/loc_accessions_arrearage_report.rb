class LocAccessionsArrearageReport < AbstractReport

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
    puts query_string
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
    extent_type_enum = Enumeration[name: "extent_extent_type"]
    items_extent_type_id = EnumerationValue[enumeration_id: extent_type_enum.id, value: "items"].id

    "select
      accession.id,
      title,
      accession_date,
      identifier,
      resource_titles,
      resource_lccns,
      extent_number,
      extent_type
    from accession
      left join
         (select
           spawned_rlshp.accession_id,
           GROUP_CONCAT(resource.title SEPARATOR '| ') as resource_titles,
           GROUP_CONCAT(resource.lccn SEPARATOR ', ') as resource_lccns
           from spawned_rlshp left join resource on resource.id = spawned_rlshp.resource_id
           group by spawned_rlshp.accession_id
         ) as resources on resources.accession_id = accession.id
      left join
        (select
          accession_id,
          GROUP_CONCAT(number SEPARATOR ', ') as extent_number,
          GROUP_CONCAT(extent_type_id SEPARATOR ', ') as extent_type
        from extent group by accession_id) as extent_cnt on extent_cnt.accession_id = accession.id

    where repo_id = #{db.literal(@repo_id)} and #{date_condition}"
  end

  def fix_row(row)

    ReportUtils.fix_identifier_format(row)
    ReportUtils.get_enum_values(row,
                                [
                                  :extent_type
                                ])

    row.delete(:id)
    unpack_resource_fields(row)
    row[:items] = 0
    if row[:extent_type]
      types = row[:extent_type].split(', ')
      numbers = row[:extent_number].split(', ')
      types.each_with_index { |t, i|
        if t.downcase == "items" && numbers[i]
          row[:items] = numbers[i].to_i
          break
        end
      }
    end
    row.delete(:extent_type)
    row.delete(:extent_number)
  end

  def identifier_field
    :accession_number
  end

  # assume a single related resource
  def unpack_resource_fields(row)
    row[:resource_titles] ||= ''
    row[:related_resource_titles] = row[:resource_titles].split('| ').first
    row.delete(:resource_titles)
    row[:related_resource_lccns] = nil
    lccn = row[:resource_lccns] ? row[:resource_lccns].split(', ').first : nil
    row.delete(:resource_lccns)
    row[:related_resource_lccns] = lccn
  end
end
