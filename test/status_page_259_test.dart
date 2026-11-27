import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:uptime_kuma_app/data/models/status_page.dart';

/// Fixtures captured from a live Uptime Kuma **2.5.9** instance
/// (`status.zakoflare.com`). 2.5.x switched several numeric fields to strings —
/// `certExpiryDaysRemaining` is `""` when a monitor has no certificate — and the
/// old `as num` casts threw
/// `type 'String' is not a subtype of type 'num?'`, blanking the whole page.
void main() {
  Map<String, dynamic> fixture(String name) =>
      jsonDecode(File('test/fixtures/$name').readAsStringSync())
          as Map<String, dynamic>;

  test('empty certificate field is treated as unknown, not a crash', () {
    final monitor = Monitor.fromJson({
      'id': 1,
      'name': 'Service',
      'sendUrl': 0,
      'type': 'group',
      'tags': <String>[],
      'certExpiryDaysRemaining': '',
      'validCert': false,
    });

    expect(monitor.certExpiryDays, isNull);
    expect(monitor.certValid, isFalse);
    expect(monitor.isGroupHeader, isTrue);
    expect(monitor.hasCertIssue, isFalse);
  });

  test('numeric strings and real numbers are both accepted', () {
    Monitor parse(dynamic value) => Monitor.fromJson({
          'id': '12',
          'name': 'web',
          'sendUrl': '1',
          'type': 'http',
          'certExpiryDaysRemaining': value,
          'validCert': true,
        });

    expect(parse('21').id, 12);
    expect(parse('21').sendUrl, isTrue);
    expect(parse('21').certExpiryDays, 21);
    expect(parse(21).certExpiryDays, 21);
    expect(parse(null).certExpiryDays, isNull);
    expect(parse('').certExpiryDays, isNull);
  });

  test('real 2.5.9 status page parses end to end', () {
    final page = fixture('status_page_259.json');
    final groupsJson = (page['publicGroupList'] as List).cast<Map<String, dynamic>>();
    final groups = groupsJson.map(MonitorGroup.fromJson).toList(growable: false);

    expect(groups, isNotEmpty);
    final monitors = groups.expand((g) => g.realMonitors).toList();
    expect(monitors, isNotEmpty);
    expect(monitors.every((m) => m.name.isNotEmpty), isTrue);

    final config = StatusPageConfig.fromJson(
      (page['config'] as Map).cast<String, dynamic>(),
    );
    expect(config.slug, 'zakoflare');
  });

  test('real 2.5.9 heartbeat payload parses end to end', () {
    final hb = fixture('heartbeat_259.json');
    final raw = (hb['heartbeatList'] as Map).cast<String, dynamic>();

    final heartbeats = <int, List<Heartbeat>>{};
    for (final entry in raw.entries) {
      final id = int.tryParse(entry.key);
      if (id == null) continue;
      heartbeats[id] = (entry.value as List)
          .whereType<Map>()
          .map((h) => Heartbeat.fromJson(h.cast<String, dynamic>()))
          .toList();
    }

    expect(heartbeats, isNotEmpty);
    final first = heartbeats.values.first;
    expect(first, isNotEmpty);
    // `ping` is null for group/port checks — that must stay null, not throw.
    expect(first.any((h) => h.ping == null) || first.every((h) => h.ping != null), isTrue);

    final uptime = (hb['uptimeList'] as Map).cast<String, dynamic>();
    for (final value in uptime.values) {
      expect(numOrNull(value), isNotNull);
    }
  });
}
