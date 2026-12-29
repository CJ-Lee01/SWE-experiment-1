namespace Weather

/-- Forecast condition categories documented by the data.gov.sg APIs, plus a
fallback that preserves unrecognized upstream text. -/
inductive Condition where
  | fair
  | fairDay
  | fairNight
  | fairWarm
  | partlyCloudy
  | partlyCloudyDay
  | partlyCloudyNight
  | cloudy
  | hazy
  | slightlyHazy
  | windy
  | mist
  | fog
  | lightRain
  | moderateRain
  | heavyRain
  | passingShowers
  | lightShowers
  | showers
  | heavyShowers
  | thunderyShowers
  | heavyThunderyShowers
  | heavyThunderyShowersGusty
  | other (text : String)
  deriving Repr, BEq, Inhabited

namespace Condition

/-- The documented forecast strings, in spec order. -/
def documented : List String :=
  [ "Fair"
  , "Fair (Day)"
  , "Fair (Night)"
  , "Fair and Warm"
  , "Partly Cloudy"
  , "Partly Cloudy (Day)"
  , "Partly Cloudy (Night)"
  , "Cloudy"
  , "Hazy"
  , "Slightly Hazy"
  , "Windy"
  , "Mist"
  , "Fog"
  , "Light Rain"
  , "Moderate Rain"
  , "Heavy Rain"
  , "Passing Showers"
  , "Light Showers"
  , "Showers"
  , "Heavy Showers"
  , "Thundery Showers"
  , "Heavy Thundery Showers"
  , "Heavy Thundery Showers with Gusty Winds"
  ]

def fromText (text : String) : Condition :=
  match text.trimAscii.toString.toLower with
  | "fair" => .fair
  | "fair (day)" => .fairDay
  | "fair (night)" => .fairNight
  | "fair and warm" => .fairWarm
  | "partly cloudy" => .partlyCloudy
  | "partly cloudy (day)" => .partlyCloudyDay
  | "partly cloudy (night)" => .partlyCloudyNight
  | "cloudy" => .cloudy
  | "hazy" => .hazy
  | "slightly hazy" => .slightlyHazy
  | "windy" => .windy
  | "mist" => .mist
  | "fog" => .fog
  | "light rain" => .lightRain
  | "moderate rain" => .moderateRain
  | "heavy rain" => .heavyRain
  | "passing showers" => .passingShowers
  | "light showers" => .lightShowers
  | "showers" => .showers
  | "heavy showers" => .heavyShowers
  | "thundery showers" => .thunderyShowers
  | "heavy thundery showers" => .heavyThunderyShowers
  | "heavy thundery showers with gusty winds" => .heavyThunderyShowersGusty
  | _ => .other text

def text : Condition → String
  | .fair => "Fair"
  | .fairDay => "Fair (Day)"
  | .fairNight => "Fair (Night)"
  | .fairWarm => "Fair and Warm"
  | .partlyCloudy => "Partly Cloudy"
  | .partlyCloudyDay => "Partly Cloudy (Day)"
  | .partlyCloudyNight => "Partly Cloudy (Night)"
  | .cloudy => "Cloudy"
  | .hazy => "Hazy"
  | .slightlyHazy => "Slightly Hazy"
  | .windy => "Windy"
  | .mist => "Mist"
  | .fog => "Fog"
  | .lightRain => "Light Rain"
  | .moderateRain => "Moderate Rain"
  | .heavyRain => "Heavy Rain"
  | .passingShowers => "Passing Showers"
  | .lightShowers => "Light Showers"
  | .showers => "Showers"
  | .heavyShowers => "Heavy Showers"
  | .thunderyShowers => "Thundery Showers"
  | .heavyThunderyShowers => "Heavy Thundery Showers"
  | .heavyThunderyShowersGusty => "Heavy Thundery Showers with Gusty Winds"
  | .other raw => raw

/-- Coarse visual category used to choose an inline icon. -/
inductive IconCategory where
  | fair
  | partlyCloudy
  | cloudy
  | rain
  | thunder
  | haze
  | wind
  | mistFog
  | unknown
  deriving Repr, BEq, Inhabited

def iconCategory : Condition → IconCategory
  | .fair | .fairDay | .fairNight | .fairWarm => .fair
  | .partlyCloudy | .partlyCloudyDay | .partlyCloudyNight => .partlyCloudy
  | .cloudy => .cloudy
  | .hazy | .slightlyHazy => .haze
  | .windy => .wind
  | .mist | .fog => .mistFog
  | .lightRain | .moderateRain | .heavyRain
  | .passingShowers | .lightShowers | .showers | .heavyShowers => .rain
  | .thunderyShowers | .heavyThunderyShowers
  | .heavyThunderyShowersGusty => .thunder
  | .other _ => .unknown

end Condition

/-- The five forecast regions in the 24-hour feed. -/
inductive Region where
  | west
  | east
  | central
  | north
  | south
  deriving Repr, BEq, Inhabited

namespace Region

def all : List Region := [.west, .east, .central, .north, .south]

def toWire : Region → String
  | .west => "west"
  | .east => "east"
  | .central => "central"
  | .north => "north"
  | .south => "south"

def display : Region → String
  | .west => "West"
  | .east => "East"
  | .central => "Central"
  | .north => "North"
  | .south => "South"

def ofWire? (s : String) : Option Region :=
  match s.trimAscii.toString.toLower with
  | "west" => some .west
  | "east" => some .east
  | "central" => some .central
  | "north" => some .north
  | "south" => some .south
  | _ => none

end Region

structure Coords where
  latitude : Float
  longitude : Float
  deriving Repr, BEq, Inhabited

structure Area where
  name : String
  coords : Option Coords
  deriving Repr, BEq, Inhabited

/-- A validity or validity-like period with raw upstream timestamps and text. -/
structure TimePeriod where
  start : String
  finish : String
  text : String
  deriving Repr, BEq, Inhabited

structure Range where
  low : Float
  high : Float
  unit : String
  deriving Repr, BEq, Inhabited

structure Wind where
  speedLow : Float
  speedHigh : Float
  direction : String
  deriving Repr, BEq, Inhabited

structure GeneralOutlook where
  validPeriod : TimePeriod
  temperature : Range
  relativeHumidity : Range
  wind : Wind
  forecast : Condition
  deriving Repr, BEq, Inhabited

/-- A nowcast entry for one area. `condition` is `none` when the area has
metadata but no matching forecast entry. -/
structure AreaForecast where
  name : String
  coords : Option Coords
  condition : Option Condition
  deriving Repr, BEq, Inhabited

structure Nowcast where
  updatedTimestamp : String
  issuedTimestamp : String
  validPeriod : TimePeriod
  forecasts : List AreaForecast
  deriving Repr, BEq, Inhabited

/-- One period from the 24-hour forecast with the five regions in wire order. -/
structure PeriodForecast where
  period : TimePeriod
  regions : List (Region × Option Condition)
  deriving Repr, BEq, Inhabited

structure DayForecast where
  date : String
  issuedTimestamp : String
  updatedTimestamp : String
  general : GeneralOutlook
  periods : List PeriodForecast
  deriving Repr, BEq, Inhabited

/-- Regional PSI or PM2.5 readings for one air-quality feed. -/
structure AirQualityFeed where
  timestamp : String
  updatedTimestamp : String
  readings : List (Region × Option Float)
  deriving Repr, BEq, Inhabited

def AirQualityFeed.readingFor (feed : AirQualityFeed) (region : Region)
    : Option Float :=
  match feed.readings.find? (fun pair => pair.1 == region) with
  | some (_, value) => value
  | none => none

inductive FeedStatus where
  | fresh
  | stale
  | unavailable
  deriving Repr, BEq, Inhabited

namespace FeedStatus

def label : FeedStatus → String
  | .fresh => "fresh"
  | .stale => "stale"
  | .unavailable => "unavailable"

end FeedStatus

/-- Result of one feed: status, optional data, last successful upstream update
timestamp, and optional error reason. -/
structure FeedState (α : Type) where
  status : FeedStatus
  data : Option α
  lastSuccessAt : Option String
  error : Option String
  deriving Repr

namespace FeedState

def unavailable (reason : String) : FeedState α :=
  { status := .unavailable, data := none, lastSuccessAt := none, error := some reason }

def isAvailable (f : FeedState α) : Bool :=
  f.status == .fresh || f.status == .stale

end FeedState

structure Snapshot where
  nowcast : FeedState Nowcast
  dayForecast : FeedState DayForecast
  deriving Repr

end Weather
