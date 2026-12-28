import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import '../models/scan_report.dart';
import '../utils/domain_classifier.dart';

class ApkChannelService {
  static const MethodChannel _channel =
      MethodChannel('com.gshabbir.deepapi/native');

  Future<ScanReport> inspectApk(String apkPath) async {
    final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
      'inspectApk',
      {'apkPath': apkPath},
    );
    if (raw == null) {
      throw StateError('Empty report returned from native channel');
    }
    return ScanReport.fromMap(raw);
  }

  Future<RuntimeSnapshot> getRuntimeSnapshot({String? packageName}) async {
    final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
      'getRuntimeSnapshot',
      {'packageName': packageName},
    );
    if (raw == null) {
      throw StateError('Empty runtime snapshot');
    }
    return RuntimeSnapshot.fromMap(raw);
  }

  Future<void> openUsageAccessSettings() async {
    await _channel.invokeMethod<bool>('openUsageAccessSettings');
  }

  Future<List<DomainProbeResult>> probeDomains(List<String> domains) async {
    final raw = await _channel.invokeMethod<List<dynamic>>(
      'probeDomains',
      {'domains': domains},
    );
    if (raw == null) return const [];
    return raw
        .whereType<Map<dynamic, dynamic>>()
        .map(DomainProbeResult.fromMap)
        .toList();
  }

  Future<File> exportJson(
    ScanReport report, {
    RuntimeSnapshot? runtime,
    List<DomainProbeResult>? probes,
  }) async {
    final grouped = DomainClassifier.groupDomains(report.domains);
    final payload = {
      'inspectorPackage': 'com.gshabbir.deepapi',
      'schemaVersion': 2,
      'fileName': report.fileName,
      'fileSizeBytes': report.fileSizeBytes,
      'totalEntries': report.totalEntries,
      'scannedEntries': report.scannedEntries,
      'entryHitStats': report.entryHitStats,
      'appLabel': report.appLabel,
      'packageName': report.packageName,
      'versionName': report.versionName,
      'versionCode': report.versionCode,
      'minSdk': report.minSdk,
      'targetSdk': report.targetSdk,
      'certHashes': report.certHashes
          .map((c) => {'sha256': c.sha256, 'sha1': c.sha1})
          .toList(),
      'groupedDomains': {
        for (final entry in grouped.entries) entry.key.label: entry.value,
      },
      'runtime': runtime == null
          ? null
          : {
              'networkConnected': runtime.networkConnected,
              'transports': runtime.transports,
              'interfaceName': runtime.interfaceName,
              'dnsServers': runtime.dnsServers,
              'usagePermissionGranted': runtime.usagePermissionGranted,
              'installedTarget': runtime.installedTarget,
            },
      'domainProbes': (probes ?? const [])
          .map((p) => {
                'domain': p.domain,
                'resolved': p.resolved,
                'ips': p.ips,
                'tcp443': p.tcp443,
                'latencyMs': p.latencyMs,
                'error': p.error,
              })
          .toList(),
      'urls': report.urls,
      'permissions': report.permissions,
    };

    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/${report.packageName}_deepapi_report.json');
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(payload),
    );
    return file;
  }

  Future<File> exportCsv(
    ScanReport report,
    List<DomainProbeResult> probes,
  ) async {
    final probeMap = {for (final p in probes) p.domain: p};
    final rows = <String>[
      'domain,category,resolved,tcp443,latency_ms,ips',
    ];
    for (final d in report.domains) {
      final cat = DomainClassifier.classify(d).label;
      final p = probeMap[d];
      final ips = (p?.ips ?? const []).join('|');
      rows.add(
        '"$d","$cat",${p?.resolved ?? false},${p?.tcp443 ?? false},${p?.latencyMs ?? -1},"$ips"',
      );
    }
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/${report.packageName}_domains.csv');
    await file.writeAsString(rows.join('\n'));
    return file;
  }
}
