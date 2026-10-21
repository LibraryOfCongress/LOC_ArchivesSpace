ArchivesSpace::Application.extend_aspace_routes(
  File.join(File.dirname(__FILE__), "routes.rb")
)

ArchivesSpace::Application.config.after_initialize do
  Plugins.add_resolve_field("repository")
end
