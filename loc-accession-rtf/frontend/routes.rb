ArchivesSpace::Application.routes.draw do
  scope AppConfig[:frontend_proxy_prefix] do
    get "/accessions/:id/download_mor", to: "loc_accessions_ext#download_mor"
    get "/accessions/:id/download_rtf", to: "loc_accessions_ext#download_rtf"
  end
end
