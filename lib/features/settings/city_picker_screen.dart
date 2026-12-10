import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme.dart';
import '../../shared/islamic_ornaments.dart';
import '../../application/schedule_sync.dart';
import '../../domain/prayer_schedule.dart';
import '../../infrastructure/device_location.dart';
import '../../l10n/mihrab_strings.dart';

/// Picks any settlement from the DUMK directory: name search, nearest by
/// GPS, or one of the built-in cities (works offline). Pops the chosen
/// [City], or null when cancelled.
class CityPickerScreen extends ConsumerStatefulWidget {
  const CityPickerScreen({super.key, required this.selected});
  final City selected;

  static Future<City?> open(BuildContext context, City selected) =>
      Navigator.of(context).push<City>(
        MaterialPageRoute(builder: (_) => CityPickerScreen(selected: selected)),
      );

  @override
  ConsumerState<CityPickerScreen> createState() => _CityPickerScreenState();
}

enum _Mode { presets, search, nearby }

class _CityPickerScreenState extends ConsumerState<CityPickerScreen> {
  final _query = TextEditingController();
  Timer? _debounce;
  int _request = 0;
  _Mode _mode = _Mode.presets;
  List<City> _results = const [];
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _onQuery(String value) {
    _debounce?.cancel();
    if (value.trim().length < 2) {
      _request++;
      setState(() {
        _mode = _Mode.presets;
        _loading = false;
        _error = null;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 400), () {
      _run(_Mode.search, () {
        return ref.read(dumkClientProvider).searchCities(value);
      });
    });
  }

  Future<void> _nearby() async {
    _query.clear();
    await _run(_Mode.nearby, () async {
      final pos = await currentDeviceLocation();
      return ref
          .read(dumkClientProvider)
          .nearestCities(pos.latitude, pos.longitude);
    });
  }

  Future<void> _run(_Mode mode, Future<List<City>> Function() load) async {
    final request = ++_request;
    setState(() {
      _mode = mode;
      _loading = true;
      _error = null;
      _results = const [];
    });
    try {
      final results = await load();
      if (!mounted || request != _request) return;
      setState(() => _results = results);
    } catch (e) {
      if (!mounted || request != _request) return;
      setState(
        () =>
            _error =
                e is StateError
                    ? e.message.toString()
                    : 'Нет связи с сервером ДУМК',
      );
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cities = _mode == _Mode.presets ? City.all : _results;
    final header = switch (_mode) {
      _Mode.presets => 'Основные города',
      _Mode.search => 'Результаты поиска',
      _Mode.nearby => 'Рядом с вами',
    };
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Населённый пункт'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          MihrabTokens.space,
          MihrabTokens.spaceSm,
          MihrabTokens.space,
          MihrabTokens.spaceLg,
        ),
        children: [
          TextField(
            controller: _query,
            autofocus: false,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: context.tr('Город или село'),
              border: const OutlineInputBorder(),
            ),
            onChanged: _onQuery,
            onSubmitted: _onQuery,
          ),
          const SizedBox(height: MihrabTokens.spaceSm),
          IslamicCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.my_location),
              title: Text(context.tr('Определить по GPS')),
              subtitle: Text(
                context.tr('Ближайший населённый пункт из справочника ДУМК'),
              ),
              enabled: !_loading,
              onTap: _nearby,
            ),
          ),
          IslamicSectionTitle(context.tr(header)),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(MihrabTokens.space),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            Padding(
              padding: const EdgeInsets.all(MihrabTokens.space),
              child: Text(context.tr(_error!), textAlign: TextAlign.center),
            )
          else if (cities.isEmpty)
            Padding(
              padding: const EdgeInsets.all(MihrabTokens.space),
              child: Text(
                context.tr('Ничего не найдено'),
                textAlign: TextAlign.center,
              ),
            )
          else
            IslamicCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < cities.length; i++) ...[
                    if (i > 0)
                      const Divider(height: 1, indent: 16, endIndent: 16),
                    ListTile(
                      title: Text(context.tr(cities[i].name)),
                      subtitle:
                          cities[i].region == null
                              ? null
                              : Text(cities[i].region!),
                      trailing:
                          _same(cities[i], widget.selected)
                              ? const Icon(Icons.check)
                              : null,
                      onTap: () => Navigator.of(context).pop(cities[i]),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// Built-in cities and their DUMK twins share official coordinates.
  static bool _same(City a, City b) =>
      a == b ||
      (a.hasDumk &&
          a.dumkLatitude == b.dumkLatitude &&
          a.dumkLongitude == b.dumkLongitude);
}
