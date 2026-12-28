import 'package:flutter/material.dart';
import '../models/scan_report.dart';
import '../utils/domain_classifier.dart';

class ReportView extends StatelessWidget {
  final ScanReport report;
  final RuntimeSnapshot? runtime;
  final List<DomainProbeResult> probes;
  final bool probing;
  final VoidCallback onExportJson;
  final VoidCallback onExportCsv;
  final VoidCallback onRefreshRuntime;
  final VoidCallback onProbeDomains;
  final VoidCallback onOpenUsageSettings;

  const ReportView({
    super.key,
    required this.report,
    required this.runtime,
    required this.probes,
    required this.probing,
    required this.onExportJson,
    required this.onExportCsv,
    required this.onRefreshRuntime,
    required this.onProbeDomains,
    required this.onOpenUsageSettings,
  });

  @override
  Widget build(BuildContext context) {
    final grouped = DomainClassifier.groupDomains(report.domains);
    final probeMap = {for (final p in probes) p.domain: p};

    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          const TabBar(
            tabs: [
              Tab(text: 'Static & Certs'),
              Tab(text: 'Runtime Activity'),
              Tab(text: 'DNS / TLS Probe'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _buildStaticTab(context, grouped, probeMap),
                _buildRuntimeTab(context),
                _buildProbeTab(context),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStaticTab(
    BuildContext context,
    Map<EndpointCategory, List<String>> grouped,
    Map<String, DomainProbeResult> probeMap,
  ) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(report.appLabel, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 4),
                Text('Package: ${report.packageName}'),
                Text(
                  'File: ${report.fileName} (${(report.fileSizeBytes / 1048576).toStringAsFixed(2)} MB)',
                ),
                Text(
                  'Version: ${report.versionName} (${report.versionCode}) | '
                  'SDK: ${report.minSdk ?? '-'} -> ${report.targetSdk ?? '-'}',
                ),
                Text(
                  'Entries: ${report.scannedEntries}/${report.totalEntries} | '
                  'Domains: ${report.domains.length}',
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      onPressed: onExportJson,
                      icon: const Icon(Icons.code),
                      label: const Text('Export JSON'),
                    ),
                    OutlinedButton.icon(
                      onPressed: onExportCsv,
                      icon: const Icon(Icons.table_chart),
                      label: const Text('Export CSV'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (report.certHashes.isNotEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Signing Certificates', style: TextStyle(fontWeight: FontWeight.bold)),
                  for (final c in report.certHashes) ...[
                    const SizedBox(height: 6),
                    SelectableText('SHA-256: ${c.sha256}', style: const TextStyle(fontSize: 12)),
                  ],
                ],
              ),
            ),
          ),
        for (final entry in grouped.entries)
          if (entry.value.isNotEmpty)
            ExpansionTile(
              initiallyExpanded: entry.key == EndpointCategory.backendApi ||
                  entry.key == EndpointCategory.baasConfig,
              title: Text('${entry.key.label} (${entry.value.length})'),
              children: [
                for (final d in entry.value)
                  ListTile(
                    dense: true,
                    title: SelectableText(d),
                    subtitle: probeMap[d] != null
                        ? Text(
                            'IPs: ${probeMap[d]!.ips.join(', ')} | TLS443: ${probeMap[d]!.tcp443} | ${probeMap[d]!.latencyMs}ms',
                            style: const TextStyle(fontSize: 11),
                          )
                        : null,
                  ),
              ],
            ),
      ],
    );
  }

  Widget _buildRuntimeTab(BuildContext context) {
    final rt = runtime;
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Network & Runtime State', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Text('Connected: ${rt?.networkConnected == true ? 'Yes' : 'No'}'),
                Text('Transports: ${(rt?.transports ?? const []).join(', ').ifEmpty('None')}'),
                Text('Interface: ${rt?.interfaceName ?? '-'}'),
                Text('DNS Servers: ${(rt?.dnsServers ?? const []).join(', ').ifEmpty('None')}'),
                Text('Usage Stats Access: ${rt?.usagePermissionGranted == true ? 'Granted' : 'Not Granted'}'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      onPressed: onRefreshRuntime,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Refresh Runtime'),
                    ),
                    OutlinedButton.icon(
                      onPressed: onOpenUsageSettings,
                      icon: const Icon(Icons.settings),
                      label: const Text('Usage Access Settings'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (rt?.installedTarget != null)
          Card(
            child: ListTile(
              title: const Text('Installed Target Package Status'),
              subtitle: Text(
                'Installed: ${rt!.installedTarget!['installed']} | '
                'Version: ${rt.installedTarget!['versionName'] ?? '-'}',
              ),
            ),
          ),
        if (rt != null && rt.recentApps.isNotEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Recent Foreground Packages (24h)', style: TextStyle(fontWeight: FontWeight.bold)),
                  for (final app in rt.recentApps)
                    ListTile(
                      dense: true,
                      title: Text(app.packageName),
                      subtitle: Text('Foreground: ${(app.totalTimeInForegroundMs / 1000).toStringAsFixed(1)}s'),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildProbeTab(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        ElevatedButton.icon(
          onPressed: probing ? null : onProbeDomains,
          icon: probing
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.dns),
          label: Text(probing ? 'Probing DNS & TLS 443...' : 'Probe Extracted Domains (DNS & TLS 443)'),
        ),
        const SizedBox(height: 8),
        for (final p in probes)
          Card(
            child: ListTile(
              title: SelectableText(p.domain),
              subtitle: Text(
                p.resolved
                    ? 'IPs: ${p.ips.join(', ')} | TLS443: ${p.tcp443 ? 'OPEN' : 'CLOSED'} | ${p.latencyMs}ms'
                    : 'Unresolved (${p.error ?? 'DNS failed'}) | ${p.latencyMs}ms',
              ),
            ),
          ),
      ],
    );
  }
}

extension _StringExt on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
