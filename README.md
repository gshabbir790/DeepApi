# DeepAPI Runtime Pro (`com.gshabbir.deepapi`)

Upgraded Flutter + Native Kotlin (`MethodChannel`) project combining static APK analysis with **runtime activity & network diagnostics**:
- Static APK inspection: signing certs (SHA-256 / SHA-1), permissions, SDK levels, streaming ZIP/DEX/XML/JSON/JS URL & domain scan.
- Runtime Activity tab:
  - Active network interface & IPv4/IPv6 inspection.
  - `UsageStatsManager` recent foreground package check (with graceful settings intent fallback).
  - Installed package lookup matching the scanned APK's `packageName` (version, install time, enabled state).
  - Live DNS resolution (`A`/`AAAA`) & TLS/TCP reachability probe for extracted domains.
- Export: JSON & CSV report sharing.
