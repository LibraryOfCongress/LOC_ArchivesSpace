require_relative '../models/rtf_generator'

class LocAccessionsExtController < ApplicationController
  include ApplicationHelper

  set_access_control "view_repository" => [:download_rtf, :download_mor]

  def download_rtf
    opts = {"resolve[]" => ["repository", "linked_agents", "related_resource", "top_container", "top_container::container_locations"]}
    @accession = JSONModel(:accession).find(params[:id], opts)
    id = [:id_0, :id_1, :id_2, :id_3].map {|id| @accession.send(id)}.compact.join("_")
    rtf = RTFGenerator.generate_rtf(@accession)
    send_data rtf, filename: "accession_#{id}.rtf", type: 'text/rtf; charset=utf-8', disposition: "attachment"
  end

  def download_mor
    @accession = fetch_resolved(:accession, params[:id], excludes: [])
    id = [:id_0, :id_1, :id_2, :id_3].map {|id| @accession.send(id)}.compact.join("_")
    rtf = RTFGenerator.generate_mor(@accession)
    send_data rtf, filename: "accession_#{id}_memo_of_receipt.rtf", type: 'text/rtf; charset=utf-8', disposition: "attachment"
  end
end
