require 'spec_helper'


FactoryBot.define do
  factory :json_loc_delete_accessions_job, class: JSONModel(:loc_delete_accessions_job)
end

describe 'LOC Delete Digital Objects' do

  let(:admin_user) {
    User.find(:username => "admin")
  }


  let(:job) do
    json = build(:json_job,
                 :job_type => 'loc_delete_accessions_job',
                 :job => build(:json_loc_delete_accessions_job, secret: "DELETE"))
    job = Job.create_from_json(json,
                               :repo_id => $repo_id,
                               :user => admin_user)
    job
  end

  it "deletes all accessions" do
    10.times { create(:json_accession) }
    expect(Accession.count).to eq 10
    job_runner = JobRunner.for(job)
    job_runner.run
    expect(Accession.count).to eq 0
  end

end
