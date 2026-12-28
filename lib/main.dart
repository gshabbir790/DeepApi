import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'models/scan_report.dart';
import 'services/apk_channel_service.dart';
import 'widgets/report_view.dart';

void main() => runApp(const DeepApiApp());

class DeepApiApp extends StatelessWidget {
  const DeepApiApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'DeepAPI Runtime Pro',
        theme: ThemeData(useMaterial3: true, colorSchemeSeed: const Color(0xff2357a5)),
        darkTheme: ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          colorSchemeSeed: const Color(0xff2357a5),
        ),
        home: const InspectorHomePage(),
      );
}

class InspectorHomePage extends StatefulWidget {
  const InspectorHomePage({super.key});

  @override
  State<InspectorHomePage> createState() => _InspectorHomePageState();
}

class _InspectorHomePageState extends State<InspectorHomePage> {
  final _service = ApkChannelService();
  bool _loading = false;
  bool _probing = false;
  String? _error;
  ScanReport? _report;
  RuntimeSnapshot? _runtime;
  List<DomainProbeResult> _probes = const [];

  Future<void> _pickAndScan() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
      _probes = const [];
    });
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['apk'],
        withData: false,
      );
      final path = picked?.files.single.path;
      if (path == null) return;
      final report = await _service.inspectApk(path);
      final runtime = await _service.getRuntimeSnapshot(packageName: report.packageName);
      if (mounted) {
        setState(() {
          _report = report;
          _runtime = runtime;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refreshRuntime() async {
    try {
      final runtime = await _service.getRuntimeSnapshot(packageName: _report?.packageName);
      if (mounted) setState(() => _runtime = runtime);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _probeDomains() async {
    final report = _report;
    if (report == null || _probing) return;
    setState(() => _probing = true);
    try {
      final results = await _service.probeDomains(report.domains);
      if (mounted) setState(() => _probes = results);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _probing = false);
    }
  }

  Future<void> _exportJson() async {
    final report = _report;
    if (report == null) return;
    final file = await _service.exportJson(report, runtime: _runtime, probes: _probes);
    await Share.shareXFiles([XFile(file.path)], text: 'DeepAPI JSON Report');
  }

  Future<void> _exportCsv() async {
    final report = _report;
    if (report == null) return;
    final file = await _service.exportCsv(report, _probes);
    await Share.shareXFiles([XFile(file.path)], text: 'DeepAPI CSV Report');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('DeepAPI Runtime Pro'),
        actions: [
          IconButton(
            onPressed: _loading ? null : _pickAndScan,
            icon: const Icon(Icons.folder_open),
            tooltip: 'Select APK',
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(_error!, style: const TextStyle(color: Colors.red)),
                  ),
                )
              : _report == null
                  ? Center(
                      child: ElevatedButton.icon(
                        onPressed: _pickAndScan,
                        icon: const Icon(Icons.android),
                        label: const Text('Pick APK File to Inspect'),
                      ),
                    )
                  : ReportView(
                      report: _report!,
                      runtime: _runtime,
                      probes: _probes,
                      probing: _probing,
                      onExportJson: _exportJson,
                      onExportCsv: _exportCsv,
                      onRefreshRuntime: _refreshRuntime,
                      onProbeDomains: _probeDomains,
                      onOpenUsageSettings: _service.openUsageAccessSettings,
                    ),
    );
  }
}
