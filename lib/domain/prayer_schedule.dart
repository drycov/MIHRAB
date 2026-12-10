import 'package:adhan/adhan.dart';
import 'package:timezone/timezone.dart' as tz;

enum PrayerKind {
  fajr('Фаджр', 'الفجر'),
  sunrise('Восход', 'الشروق'),
  dhuhr('Зухр', 'الظهر'),
  asr('Аср', 'العصر'),
  maghrib('Магриб', 'المغرب'),
  isha('Иша', 'العشاء');

  const PrayerKind(this.label, this.arabic);
  final String label;
  final String arabic;
  bool get obligatory => this != sunrise;
}

class City {
  const City(
    this.name,
    this.latitude,
    this.longitude,
    this.zone, {
    this.dumkLatitude,
    this.dumkLongitude,
    this.dumkId,
    this.region,
  });
  final String name;
  final double latitude, longitude;
  final String zone;

  /// Exact coordinates of the settlement in the DUMK `/cities/` directory.
  /// The official timetable is requested with these strings verbatim.
  final String? dumkLatitude, dumkLongitude;

  /// Identifier and region from the DUMK directory (null for built-in cities).
  final int? dumkId;
  final String? region;
  bool get hasDumk => dumkLatitude != null && dumkLongitude != null;

  /// Kazakhstan uses a single UTC+5 offset since 2024-03-01; every DUMK
  /// settlement reports `timezone: "5"`.
  static const kazakhstanZone = 'Asia/Almaty';
  static final _coordinate = RegExp(r'^-?\d{1,3}(\.\d+)?$');

  /// Builds a city from a DUMK `/cities/` item. Throws [FormatException]
  /// on missing or out-of-range fields.
  factory City.fromDumk(Map<String, dynamic> json) {
    final title = json['title'];
    final lat = json['lat'], lng = json['lng'];
    if (title is! String || title.trim().isEmpty) {
      throw const FormatException('DUMK city: title');
    }
    if (lat is! String ||
        lng is! String ||
        !_coordinate.hasMatch(lat) ||
        !_coordinate.hasMatch(lng)) {
      throw const FormatException('DUMK city: coordinates');
    }
    final latitude = double.parse(lat), longitude = double.parse(lng);
    if (latitude.abs() > 90 || longitude.abs() > 180) {
      throw const FormatException('DUMK city: coordinates');
    }
    final id = json['id'];
    final region = json['region'];
    return City(
      title.trim(),
      latitude,
      longitude,
      kazakhstanZone,
      dumkLatitude: lat,
      dumkLongitude: lng,
      dumkId: id is int ? id : null,
      region: region is String && region.isNotEmpty ? region : null,
    );
  }

  Map<String, Object?> toJson() => {
    'name': name,
    'latitude': latitude,
    'longitude': longitude,
    'zone': zone,
    if (dumkLatitude != null) 'dumkLatitude': dumkLatitude,
    if (dumkLongitude != null) 'dumkLongitude': dumkLongitude,
    if (dumkId != null) 'dumkId': dumkId,
    if (region != null) 'region': region,
  };

  /// Restores a stored city. The caller must verify that [zone] exists.
  factory City.fromJson(Map<String, dynamic> json) {
    final name = json['name'], zone = json['zone'];
    final lat = json['latitude'], lng = json['longitude'];
    final dumkLat = json['dumkLatitude'], dumkLng = json['dumkLongitude'];
    if (name is! String ||
        zone is! String ||
        lat is! num ||
        lng is! num ||
        lat.abs() > 90 ||
        lng.abs() > 180 ||
        (dumkLat != null &&
            (dumkLat is! String || !_coordinate.hasMatch(dumkLat))) ||
        (dumkLng != null &&
            (dumkLng is! String || !_coordinate.hasMatch(dumkLng)))) {
      throw const FormatException('Stored city');
    }
    final id = json['dumkId'], region = json['region'];
    return City(
      name,
      lat.toDouble(),
      lng.toDouble(),
      zone,
      dumkLatitude: dumkLat as String?,
      dumkLongitude: dumkLng as String?,
      dumkId: id is int ? id : null,
      region: region is String ? region : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is City &&
      other.name == name &&
      other.latitude == latitude &&
      other.longitude == longitude &&
      other.zone == zone &&
      other.dumkLatitude == dumkLatitude &&
      other.dumkLongitude == dumkLongitude;

  @override
  int get hashCode =>
      Object.hash(name, latitude, longitude, zone, dumkLatitude, dumkLongitude);

  static const all = [
    City(
      'Усть-Каменогорск',
      49.948,
      82.628,
      'Asia/Almaty',
      dumkLatitude: '49.948325',
      dumkLongitude: '82.627848',
    ),
    City(
      'Алматы',
      43.238,
      76.945,
      'Asia/Almaty',
      dumkLatitude: '43.238293',
      dumkLongitude: '76.945465',
    ),
    City(
      'Астана',
      51.169,
      71.449,
      'Asia/Almaty',
      dumkLatitude: '51.133333',
      dumkLongitude: '71.433333',
    ),
    City(
      'Шымкент',
      42.315,
      69.59,
      'Asia/Almaty',
      dumkLatitude: '42.368009',
      dumkLongitude: '69.612769',
    ),
    City(
      'Актау',
      43.65,
      51.15,
      'Asia/Aqtau',
      dumkLatitude: '43.635379',
      dumkLongitude: '51.169135',
    ),
  ];
}

class PrayerSlot {
  const PrayerSlot(this.kind, this.time);
  final PrayerKind kind;
  final tz.TZDateTime time;
}

class PrayerSchedule {
  static List<PrayerSlot> forDay(
    City city,
    DateTime day, {
    bool hanafi = true,
  }) {
    final zone = tz.getLocation(city.zone);
    final params = CalculationMethod.muslim_world_league.getParameters();
    params.madhab = hanafi ? Madhab.hanafi : Madhab.shafi;
    final times = PrayerTimes.utc(
      Coordinates(city.latitude, city.longitude),
      DateComponents(day.year, day.month, day.day),
      params,
    );
    final raw = [
      times.fajr,
      times.sunrise,
      times.dhuhr,
      times.asr,
      times.maghrib,
      times.isha,
    ];
    return List.generate(
      raw.length,
      (i) => PrayerSlot(PrayerKind.values[i], tz.TZDateTime.from(raw[i], zone)),
    );
  }

  static PrayerSlot next(City city, DateTime instant, {bool hanafi = true}) {
    final now = tz.TZDateTime.from(instant, tz.getLocation(city.zone));
    final today = forDay(city, now, hanafi: hanafi);
    for (final slot in today) {
      if (slot.kind.obligatory && slot.time.isAfter(now)) return slot;
    }
    return forDay(
      city,
      DateTime(now.year, now.month, now.day + 1),
      hanafi: hanafi,
    ).first;
  }
}
