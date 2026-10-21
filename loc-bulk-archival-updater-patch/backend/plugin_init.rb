class BulkArchivalObjectUpdater

  alias_method :initialize_orig, :initialize

  def initialize(filename, parameters)
    initialize_orig(filename, parameters)
    @attached_top_containers_have_been_reported = false
  end

  def run
    check_sheet(filename)

    column_by_path = extract_columns(filename)

    subrecord_columns = find_subrecord_columns(column_by_path)

    DB.open(true) do |db|
      resource_id = resource_ids_in_play(filename).fetch(0)

      @top_containers_in_resource = subrecord_columns[:top_container] ? extract_top_containers_for_resource(db, resource_id) : {}

      if SpreadsheetBuilder.related_accessions_enabled?
        @accessions_in_sheet = subrecord_columns[:related_accession] ? extract_accessions_from_sheet(db, filename, subrecord_columns[:related_accession]) : {}
      end

      if create_missing_top_containers? && subrecord_columns[:top_container]
        top_containers_in_sheet = extract_top_containers_from_sheet(filename, subrecord_columns[:top_container])
        create_missing_top_containers(top_containers_in_sheet)
      end

      if subrecord_columns[:digital_object]
        digital_objects_in_sheet = extract_digital_objects_from_sheet(filename, subrecord_columns[:digital_object])
        @digital_object_id_to_uri_map = apply_digital_objects_changes(digital_objects_in_sheet, db)
      end

      batch_rows(filename) do |batch|
        to_process = batch.map {|row| [Integer(row.fetch('id')), row]}.to_h

        ao_objs = ArchivalObject.filter(:id => to_process.keys).all
        ao_jsons = ArchivalObject.sequel_to_jsonmodel(ao_objs)

        ao_objs.zip(ao_jsons).each do |ao, ao_json|
          process_row(to_process.fetch(ao.id), ao, ao_json, column_by_path, subrecord_columns)
        end
      end

      if errors.length > 0
        raise BulkUpdateFailed.new(errors)
      end

      if updated_uris.length
        Resource[resource_id].reindex_top_containers
      end
    end

    {
      updated_uris: updated_uris
    }
  end

  def process_row(row, ao, ao_json, column_by_path, subrecord_columns)
    record_changed = false

    subrecord_updates_by_index = {}
    instance_updates_by_index = {}
    digital_object_updates_by_index = {}
    related_accession_updates_by_index = {}
    lang_material_updates_by_index = {:language_and_script => {}, :note_langmaterial => {}}

    notes_by_type = {}

    begin
      row.values.each do |path, value|
        column = column_by_path.fetch(path)

        next unless subrecord_columns[column.jsonmodel]

        # fields on the AO
        if column.jsonmodel == :archival_object
          record_changed = apply_archival_object_column(row, column, path, value, ao_json) || record_changed

          # notes
        elsif path.start_with?('note/')
          if path =~ /note\/([a-z_-]+)\/.*/
            note_type = $1
            note_jsonmodel = SpreadsheetBuilder.note_jsonmodel_for_type(note_type)

            record_changed = apply_notes_column(row, column, value, ao_json, notes_by_type, note_jsonmodel, note_type) || record_changed
          else
            raise "note column path doesn't comply with note/{note_type}/{field}: #{path}"
          end

          # subrecords
        elsif SpreadsheetBuilder::SUBRECORDS_OF_INTEREST.include?(column.jsonmodel)
          subrecord_updates_by_index[column.property_name] ||= {}

          clean_value = column.sanitise_incoming_value(value)

          subrecord_updates_by_index[column.property_name][column.index] ||= {}
          subrecord_updates_by_index[column.property_name][column.index][column.name.to_s] = clean_value

          # instances
        elsif column.jsonmodel == :instance
          instance_updates_by_index[column.index] ||= {}

          clean_value = column.sanitise_incoming_value(value)

          instance_updates_by_index[column.index][column.name.to_s] = clean_value

        # digital objects
        elsif column.jsonmodel == :digital_object
          digital_object_updates_by_index[column.index] ||= {}

          clean_value = column.sanitise_incoming_value(value)

          digital_object_updates_by_index[column.index][column.name.to_s] = clean_value

        # related accessions
        elsif column.jsonmodel == :related_accession
          related_accession_updates_by_index[column.index] ||= {}
          related_accession_updates_by_index[column.index][column.name.to_s] = column.sanitise_incoming_value(value)

        elsif column.jsonmodel == :language_and_script
          lang_material_updates_by_index[:language_and_script][column.index] ||= {}
          lang_material_updates_by_index[:language_and_script][column.index][column.name.to_s] = column.sanitise_incoming_value(value)

        elsif column.jsonmodel == :note_langmaterial
          lang_material_updates_by_index[:note_langmaterial][column.index] ||= {}
          lang_material_updates_by_index[:note_langmaterial][column.index] = column.sanitise_incoming_value(value)

        else
          Log.error("Not able to handle column: #{column.path}")
        end
      end

      record_changed = apply_sub_record_updates(row, ao_json, subrecord_updates_by_index) || record_changed

      unless instance_updates_by_index.empty? && digital_object_updates_by_index.empty?
        record_changed = apply_instance_updates(row, ao_json, instance_updates_by_index, digital_object_updates_by_index) || record_changed
      end

      if SpreadsheetBuilder.related_accessions_enabled?
        record_changed = apply_related_accession_updates(row, ao_json, related_accession_updates_by_index) || record_changed
      end

      record_changed = apply_lang_material_updates(row, ao_json, lang_material_updates_by_index) || record_changed

      if apply_deletes?
        record_changed = delete_empty_notes(ao_json) || record_changed
      end

      # Apply changes to the Archival Object!
      if record_changed
        ao_json['position'] = nil
        ao.update_from_json(ao_json, skip_reindex_top_containers: true)

        info_messages.push("Updated archival object #{ao.id} - #{ao_json.display_string}")

        updated_uris << ao_json['uri']
      end

    rescue ArgumentError => arg_error
      if arg_error.message == 'invalid date'
        errors << {
          sheet: SpreadsheetBuilder::SHEET_NAME,
          json_property: 'N/A',
          row: row.row_number,
          errors: ['Invalid date detected'],
        }
      else
        raise arg_error
      end

    rescue JSONModel::ValidationException => validation_errors
      validation_errors.errors.each do |json_property, messages|
        errors << {
          sheet: SpreadsheetBuilder::SHEET_NAME,
          json_property: json_property,
          row: row.row_number,
          errors: messages,
        }
      end
    end
  end

  def missing_top_container_error_message(container, available_top_containers)
    message = ""

    message += "Top container not found attached within resource: #{container.inspect}\n"
    message += "Set 'create_missing_top_containers' to true inside AppConfig, to create Top Containers that do not exist.\n"
    unless @attached_top_containers_have_been_reported
      message += "The following top containers are attached within this resource:\n"
      message += available_top_containers.map do |tc|
        "#{ tc.inspect }\n"
      end.join("")
    end
    @attached_top_containers_have_been_reported = true
    message
  end
end
