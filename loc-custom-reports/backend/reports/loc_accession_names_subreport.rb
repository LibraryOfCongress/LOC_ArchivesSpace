class LocAccessionNamesSubreport < AccessionNamesSubreport

  def get_content_in_text_format
    content = self.get_content
    return "" unless content
    content.map { |row|
      next unless row.is_a?(Hash)
      str = row[:name]
      if row[:function]
        str += " (#{row[:function]})"
      end
      str
    }.join("\n")
  end

end
