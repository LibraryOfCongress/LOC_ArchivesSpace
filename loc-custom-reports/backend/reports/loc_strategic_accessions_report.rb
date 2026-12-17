class LocStrategicAccessionsReport < AbstractReport

  require_relative '../lib/extent_type_map'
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

  def query_string
    date_condition = if @date_scope
                      "accession_date >
                      #{db.literal(@from.split(' ')[0].gsub('-', ''))}
                      and accession_date <
                      #{db.literal(@to.split(' ')[0].gsub('-', ''))}"
                     else
                       '1=1'
                     end
    "select
      accession.id,
      identifier,
      title,
      acquisition_type_id as acquisition_type,
      is_new,
      extent_number,
      extent_type,
      string_3,
      date_received_by_library
    from accession
      left join
        (select
          accession_id,
          GROUP_CONCAT(number SEPARATOR ', ') as extent_number,
          GROUP_CONCAT(extent_type_id SEPARATOR ', ') as extent_type
        from extent group by accession_id) as extent_cnt on extent_cnt.accession_id = accession.id
      left join
        user_defined on user_defined.accession_id = accession.id
    where repo_id = #{db.literal(@repo_id)} and #{date_condition}"
  end

  def fix_row(row)
    ReportUtils.fix_identifier_format(row)
    ReportUtils.fix_boolean_fields(row, [:is_new])
    ReportUtils.get_enum_values(row, [:acquisition_type, :extent_type])

    types_of_interest.each do |type|
      row[type.intern] ||= 0
    end
    extent_types = row[:extent_type] ? row[:extent_type].downcase.split(', ') : []
    extent_numbers = row[:extent_number] ? row[:extent_number].split(', ') : []
    extent_data = extent_types.zip(extent_numbers).map {|tuple|
      if type_map.has_key?(tuple[0])
        tuple[0] = type_map[tuple[0]]
      end
      tuple
    }.select {|tuple|
      types_of_interest.include?(tuple[0])
    }
    extent_data.each do |tuple|
      col = tuple[0].intern
      count = tuple[1].to_i
      row[col] += count
    end
    row.delete(:extent_type)
    row.delete(:extent_number)
    row.delete(:id)
    if row[:string_3]
      row[:arrearage_code] = row[:string_3]
    else
      row[:arrearage_code] = nil
    end
    row.delete(:string_3)
  end

  def identifier_field
    :identifier
  end
end
