module LocExtentTypeMap

  TYPE_MAP = {
    "drawings" => "pictorial material",
    "negatives" => "pictorial material",
    "photographs" => "pictorial material",
    "posters" => "pictorial material",
    "prints" => "pictorial material",
    "transparencies" => "pictorial material",
    "microforms" => 'manuscripts (tangible)',
    "oversize" => 'manuscripts (tangible)',
    "volumes" => 'manuscripts (tangible)',
    "moving images" => 'moving images (analog, digital)'
  }

  TYPES_OF_INTEREST = [
    "item",
    "items",
    "manuscripts (tangible)",
    "pictorial material",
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
    "gigabytes"
  ]

  def types_of_interest
    TYPES_OF_INTEREST
  end

  def type_map
    TYPE_MAP
  end
end
