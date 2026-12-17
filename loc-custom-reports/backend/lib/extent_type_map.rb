module LocExtentTypeMap

  TYPE_MAP = {
    "drawings" => "prints and drawings",
    "negatives" => "photographs",
    "prints" => "prints and drawings",
    "transparencies" => "photographs",
    "oversize" => 'manuscripts (tangible)',
    "volumes" => 'manuscripts (tangible)',
    "moving images" => 'moving images (analog, digital)',
    "linear_feet" => "linear feet"
  }

  TYPES_OF_INTEREST = [
    "item",
    "items",
    "manuscripts (tangible)",
    "maps",
    "moving images (analog, digital)",
    "music",
    "pamphlets",
    "sound recordings",
    "incunabula",
    "other",
    "digital photos",
    "digital manuscripts",
    "digital moving images",
    "digital sound recordings",
    "tangible media carriers",
    "datasets",
    "digital maps/cartographic materials",
    "digital notated music",
    "digital design files",
    "gigabytes",
    "microforms",
    "linear feet",
    "prints and drawings",
    "posters",
    "photographs"
  ]

  def types_of_interest
    TYPES_OF_INTEREST
  end

  def type_map
    TYPE_MAP
  end
end
