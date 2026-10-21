class LocDeleteAccessionsRunner < JobRunner

  register_for_job_type('loc_delete_accessions_job', :create_permissions => :administer_system)

  def run
    ticker = Ticker.new(@job)

    repo_id_to_delete = @job.repo_id #Repository[repo_code: @job.job['repository']].id
    passphrase = @job.job['secret']

    begin
      raise "Can't find reppository" unless repo_id_to_delete
      raise "Wrong passphrase" unless passphrase == "DELETE"

      ticker.log("Deleting Accessions in this repository")

      RequestContext.open(repo_id: repo_id_to_delete, current_username: @job.owner.username) do
        Accession.filter(repo_id: repo_id_to_delete).each do |accession|
          ticker.log("deleting #{accession.title}")
          accession.delete
        end
      end
      ticker.log("Deletion of accessions in repository #{repo_id_to_delete} is complete.")
    rescue Exception => e
      ticker.log("Job failed: #{e.inspect}")
      e.backtrace.each do |line|
        ticker.log(line)
      end
      raise e
    end
  end

end
