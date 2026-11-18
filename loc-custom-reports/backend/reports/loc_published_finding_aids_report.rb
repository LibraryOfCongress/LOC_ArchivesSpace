class LocPublishedFindingAidsReport < AbstractReport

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

      @from = DateTime.parse(from)
      @to = DateTime.parse(to)

      info[:scoped_by_date_range] = "#{@from} & #{@to}"
    end
  end

  def query_string
    event_type_enum = Enumeration[name: "event_event_type"]
    publication_value_id = EnumerationValue[enumeration_id: event_type_enum.id, value: "publication"].id
    outcome_enum = Enumeration[name: "event_outcome"]
    fulfilled_value_id = EnumerationValue[enumeration_id: outcome_enum.id, value: "fulfilled"].id
    portion_enum = Enumeration[name: "extent_portion"]
    whole_value_id = EnumerationValue[enumeration_id: portion_enum.id, value: "whole"].id
    extent_type_enum = Enumeration[name: "extent_extent_type"]

    "select
      event.id,
      event.timestamp,
      date.expression as date,
      date.begin,
      date.end,
      date_type_id as date_type,
      resource.title as resource_title,
      extents.extent_number,
      extents.extent_type
    from event
      left join date on date.event_id = event.id
      left join event_link_rlshp on event_link_rlshp.event_id = event.id
      left join resource on resource.id = event_link_rlshp.resource_id
      left join
        (select
           extent.resource_id,
           GROUP_CONCAT(extent.number SEPARATOR ', ') as extent_number,
           GROUP_CONCAT(extent_type_id SEPARATOR ', ') as extent_type
           from extent
           where extent.portion_id = #{db.literal(whole_value_id)}
           group by extent.resource_id
        ) as extents on extents.resource_id = resource.id
      where event.repo_id = #{db.literal(@repo_id)}
        and event.event_type_id = #{db.literal(publication_value_id)}
        and event.outcome_id = #{db.literal(fulfilled_value_id)}"
  end

  def fix_row(row)
    if row[:date_type]
      date_type = EnumerationValue.get_or_die(row[:date_type]).value
      row[:date_type] = date_type
    end

    ReportUtils.get_enum_values(row,
                                [
                                  :extent_type
                                ])

    row[:items] = 0
    if row[:extent_type]
      types = row[:extent_type].split(', ')
      numbers = row[:extent_number].split(', ')
      types.each_with_index { |t, i|
        if ["items", "item"].include?(t.downcase) && numbers[i]
          row[:items] += numbers[i].to_i
        end
      }
    end
    row.delete(:extent_type)
    row.delete(:extent_number)
    row[:begin] = coerce_date(row[:begin])
    row[:end] = coerce_date(row[:end], true)
  end

  def identifier_field
    :accession_number
  end

  def get_content
    array = super
    array.filter_map { |row| process_dates(row) }
  end

  def process_dates(row)
    keep_row = false
    expression = row[:date] # not using this as of now
    if row[:timestamp] && (!@date_scope || \
                           (@from < row[:timestamp] && row[:timestamp] < @to))
      row[:date] = row[:timestamp].strftime("%Y-%m-%d")
      keep_row = true
    elsif row[:timestamp].nil?
      if row[:date_type] == "single"
        if !@date_scope || (row[:begin] > @from)
          row[:date] = row[:begin].strftime("%Y-%m-%d")
          keep_row = true
        end
      elsif %w(bulk inclusive range).include?(row[:date_type])
        if (!@date_scope) || \
           (row[:begin] < @from && @from < row[:end]) || \
           (row[:begin] < @to && @to < row[:end]) || \
           (@from < row[:begin] && row[:end] < @to)
          row[:date] = "#{row[:begin].strftime('%Y-%m-%d')} - #{row[:end].strftime('%Y-%m-%d')}"
          keep_row = true
        end
      end
    end
    if keep_row
      return row.except!(:date_type, :timestamp, :begin, :end, :expression)
    else
      return nil
    end
  end

  def coerce_date(date_str, is_end_date=false, acc=[])
    if date_str.nil? && acc.empty?
      nil
    elsif acc.size == 3
      DateTime.new(*acc).to_time
    elsif date_str.nil?
      acc << (is_end_date ? -1 : 1)
      coerce_date(nil, is_end_date, acc)
    else
      first, rest = date_str.gsub(/\s*-\s*/, '-').split('-', 2)
      acc << first.to_i
      coerce_date(rest, is_end_date, acc)
    end
  end
end
