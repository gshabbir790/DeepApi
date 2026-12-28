class CertHash {
  final String sha256;
  final String sha1;

  CertHash({required this.sha256, required this.sha1});

  factory CertHash.fromMap(Map<dynamic, dynamic> map) => CertHash(
        sha256: (map['sha256'] ?? '').toString(),
        sha1: (map['sha1'] ?? '').toString(),
      );
}

class DomainProbeResult {
  final String domain;
  final bool resolved;
  final List<String> ips;
  final bool tcp443;
  final int latencyMs;
  final String? error;

  DomainProbeResult({
    required this.domain,
    required this.resolved,
    required this.ips,
    required this.tcp443,
    required this.latencyMs,
    this.error,
  });

  factory DomainProbeResult.fromMap(Map<dynamic, dynamic> map) => DomainProbeResult(
        domain: (map['domain'] ?? '').toString(),
        resolved: map['resolved'] == true,
        ips: List<String>.from(map['ips'] ?? const []),
        tcp443: map['tcp443'] == true,
        latencyMs: (map['latencyMs'] as num?)?.toInt() ?? 0,
        error: map['error']?.toString(),
      );
}

class RecentAppUsage {
  final String packageName;
  final int lastTimeUsed;
  final int totalTimeInForegroundMs;

  RecentAppUsage({
    required this.packageName,
    required this.lastTimeUsed,
    required this.totalTimeInForegroundMs,
  });

  factory RecentAppUsage.fromMap(Map<dynamic, dynamic> map) => RecentAppUsage(
        packageName: (map['packageName'] ?? '').toString(),
        lastTimeUsed: (map['lastTimeUsed'] as num?)?.toInt() ?? 0,
        totalTimeInForegroundMs:
            (map['totalTimeInForegroundMs'] as num?)?.toInt() ?? 0,
      );
}

class RuntimeSnapshot {
  final bool networkConnected;
  final List<String> transports;
  final String interfaceName;
  final List<String> dnsServers;
  final bool usagePermissionGranted;
  final Map<String, dynamic>? installedTarget;
  final List<RecentAppUsage> recentApps;

  RuntimeSnapshot({
    required this.networkConnected,
    required this.transports,
    required this.interfaceName,
    required this.dnsServers,
    required this.usagePermissionGranted,
    required this.installedTarget,
    required this.recentApps,
  });

  factory RuntimeSnapshot.fromMap(Map<dynamic, dynamic> map) {
    final appsRaw = (map['recentApps'] as List<dynamic>? ?? []);
    final installedRaw = map['installedTarget'];
    return RuntimeSnapshot(
      networkConnected: map['networkConnected'] == true,
      transports: List<String>.from(map['transports'] ?? const []),
      interfaceName: (map['interfaceName'] ?? 'unknown').toString(),
      dnsServers: List<String>.from(map['dnsServers'] ?? const []),
      usagePermissionGranted: map['usagePermissionGranted'] == true,
      installedTarget: installedRaw is Map
          ? installedRaw.map((k, v) => MapEntry(k.toString(), v))
          : null,
      recentApps: appsRaw
          .whereType<Map<dynamic, dynamic>>()
          .map(RecentAppUsage.fromMap)
          .toList(),
    );
  }
}

class ScanReport {
  final String fileName;
  final int fileSizeBytes;
  final String packageName;
  final String appLabel;
  final String versionName;
  final int versionCode;
  final int? minSdk;
  final int? targetSdk;
  final int totalEntries;
  final int scannedEntries;
  final List<CertHash> certHashes;
  final List<String> permissions;
  final List<String> domains;
  final List<String> urls;
  final Map<String, int> entryHitStats;

  ScanReport({
    required this.fileName,
    required this.fileSizeBytes,
    required this.packageName,
    required this.appLabel,
    required this.versionName,
    required this.versionCode,
    required this.minSdk,
    required this.targetSdk,
    required this.totalEntries,
    required this.scannedEntries,
    required this.certHashes,
    required this.permissions,
    required this.domains,
    required this.urls,
    required this.entryHitStats,
  });

  factory ScanReport.fromMap(Map<dynamic, dynamic> map) {
    final certsRaw = (map['certHashes'] as List<dynamic>? ?? []);
    final statsRaw = (map['entryHitStats'] as Map<dynamic, dynamic>? ?? {});
    return ScanReport(
      fileName: (map['fileName'] ?? '').toString(),
      fileSizeBytes: (map['fileSizeBytes'] as num?)?.toInt() ?? 0,
      packageName: (map['packageName'] ?? '').toString(),
      appLabel: (map['appLabel'] ?? '').toString(),
      versionName: (map['versionName'] ?? '').toString(),
      versionCode: (map['versionCode'] as num?)?.toInt() ?? -1,
      minSdk: (map['minSdk'] as num?)?.toInt(),
      targetSdk: (map['targetSdk'] as num?)?.toInt(),
      totalEntries: (map['totalEntries'] as num?)?.toInt() ?? 0,
      scannedEntries: (map['scannedEntries'] as num?)?.toInt() ?? 0,
      certHashes: certsRaw
          .whereType<Map<dynamic, dynamic>>()
          .map(CertHash.fromMap)
          .toList(),
      permissions: List<String>.from(map['permissions'] ?? const []),
      domains: List<String>.from(map['domains'] ?? const []),
      urls: List<String>.from(map['urls'] ?? const []),
      entryHitStats: statsRaw.map(
        (k, v) => MapEntry(k.toString(), (v as num?)?.toInt() ?? 0),
      ),
    );
  }
}
