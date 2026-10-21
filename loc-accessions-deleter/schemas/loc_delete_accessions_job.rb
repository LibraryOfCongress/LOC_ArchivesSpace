{
  :schema => {
    "$schema" => "http://www.archivesspace.org/archivesspace.json",
    "version" => 1,
    "type" => "object",

    "properties" => {
      "secret" => {
        "type" => "string", "ifmissing" => "error"
      },
    }
  }
}
