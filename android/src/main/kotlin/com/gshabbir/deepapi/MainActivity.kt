package com.gshabbir.deepapi

import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.ConnectivityManager
import android.net.LinkProperties
import android.net.NetworkCapabilities
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.BufferedInputStream
import java.io.ByteArrayOutputStream
import java.io.File
import java.net.InetAddress
import java.net.InetSocketAddress
import java.net.Socket
import java.security.MessageDigest
import java.util.zip.ZipInputStream

class MainActivity : FlutterActivity() {
    private val channelName = "com.gshabbir.deepapi/native"

    private val urlRegex = Regex(
        """https?://[A-Za-z0-9.-]+\.[A-Za-z]{2,}(?::\d+)?(?:/[^\s"'<>\\)\x00-\x1f]*)?"""
    )

    private val ignoredHosts = setOf(
        "schemas.android.com",
        "www.w3.org",
        "ns.adobe.com",
        "developer.android.com",
        "purl.org",
        "xmlpull.org"
    )

    private val scannableExtensions = setOf(
        ".dex", ".xml", ".json", ".txt", ".js", ".properties", ".cfg", ".html"
    )

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "inspectApk" -> {
                        val apkPath = call.argument<String>("apkPath")
                        if (apkPath.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "apkPath is required", null)
                            return@setMethodCallHandler
                        }
                        Thread {
                            try {
                                val report = inspectApk(apkPath)
                                runOnUiThread { result.success(report) }
                            } catch (e: Exception) {
                                runOnUiThread {
                                    result.error("INSPECT_FAILED", e.message, e.stackTraceToString())
                                }
                            }
                        }.start()
                    }
                    "getRuntimeSnapshot" -> {
                        val targetPackage = call.argument<String>("packageName")
                        Thread {
                            try {
                                val snap = getRuntimeSnapshot(targetPackage)
                                runOnUiThread { result.success(snap) }
                            } catch (e: Exception) {
                                runOnUiThread {
                                    result.error("RUNTIME_FAILED", e.message, e.stackTraceToString())
                                }
                            }
                        }.start()
                    }
                    "openUsageAccessSettings" -> {
                        try {
                            val intent = Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS)
                            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("SETTINGS_FAILED", e.message, null)
                        }
                    }
                    "probeDomains" -> {
                        val domains = call.argument<List<String>>("domains") ?: emptyList()
                        Thread {
                            try {
                                val probes = probeDomains(domains.take(40))
                                runOnUiThread { result.success(probes) }
                            } catch (e: Exception) {
                                runOnUiThread {
                                    result.error("PROBE_FAILED", e.message, null)
                                }
                            }
                        }.start()
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun getRuntimeSnapshot(targetPackage: String?): Map<String, Any?> {
        val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        val activeNetwork = cm.activeNetwork
        val caps = activeNetwork?.let { cm.getNetworkCapabilities(it) }
        val linkProps: LinkProperties? = activeNetwork?.let { cm.getLinkProperties(it) }

        val transports = mutableListOf<String>()
        if (caps != null) {
            if (caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)) transports.add("WIFI")
            if (caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR)) transports.add("CELLULAR")
            if (caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET)) transports.add("ETHERNET")
            if (caps.hasTransport(NetworkCapabilities.TRANSPORT_VPN)) transports.add("VPN")
        }

        val dnsServers = linkProps?.dnsServers?.mapNotNull { it.hostAddress } ?: emptyList()
        val interfaces = linkProps?.interfaceName ?: "unknown"

        val installedInfo: Map<String, Any?>? = if (!targetPackage.isNullOrBlank()) {
            try {
                val pi = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    packageManager.getPackageInfo(targetPackage, PackageManager.PackageInfoFlags.of(0))
                } else {
                    @Suppress("DEPRECATION")
                    packageManager.getPackageInfo(targetPackage, 0)
                }
                mapOf(
                    "installed" to true,
                    "versionName" to (pi.versionName ?: "unknown"),
                    "firstInstallTime" to pi.firstInstallTime,
                    "lastUpdateTime" to pi.lastUpdateTime
                )
            } catch (_: Exception) {
                mapOf("installed" to false)
            }
        } else null

        val recentApps = mutableListOf<Map<String, Any?>>()
        var usagePermissionGranted = false
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP_MR1) {
            val usm = getSystemService(Context.USAGE_STATS_SERVICE) as? UsageStatsManager
            val now = System.currentTimeMillis()
            val stats = usm?.queryUsageStats(
                UsageStatsManager.INTERVAL_DAILY,
                now - 24L * 60L * 60L * 1000L,
                now
            )
            if (!stats.isNullOrEmpty()) {
                usagePermissionGranted = true
                stats.filter { it.lastTimeUsed > 0L }
                    .sortedByDescending { it.lastTimeUsed }
                    .take(15)
                    .forEach { usage ->
                        recentApps.add(
                            mapOf(
                                "packageName" to usage.packageName,
                                "lastTimeUsed" to usage.lastTimeUsed,
                                "totalTimeInForegroundMs" to usage.totalTimeInForeground
                            )
                        )
                    }
            }
        }

        return mapOf(
            "networkConnected" to (activeNetwork != null && caps != null),
            "transports" to transports,
            "interfaceName" to interfaces,
            "dnsServers" to dnsServers,
            "usagePermissionGranted" to usagePermissionGranted,
            "installedTarget" to installedInfo,
            "recentApps" to recentApps
        )
    }

    private fun probeDomains(domains: List<String>): List<Map<String, Any?>> {
        return domains.map { host ->
            val start = System.currentTimeMillis()
            try {
                val addresses = InetAddress.getAllByName(host)
                val ips = addresses.mapNotNull { it.hostAddress }.distinct()
                var tcp443 = false
                try {
                    Socket().use { sock ->
                        sock.connect(InetSocketAddress(host, 443), 1800)
                        tcp443 = true
                    }
                } catch (_: Exception) {
                    tcp443 = false
                }
                val latency = System.currentTimeMillis() - start
                mapOf(
                    "domain" to host,
                    "resolved" to ips.isNotEmpty(),
                    "ips" to ips.take(6),
                    "tcp443" to tcp443,
                    "latencyMs" to latency
                )
            } catch (e: Exception) {
                val latency = System.currentTimeMillis() - start
                mapOf(
                    "domain" to host,
                    "resolved" to false,
                    "ips" to emptyList<String>(),
                    "tcp443" to false,
                    "latencyMs" to latency,
                    "error" to (e.message ?: "resolution failed")
                )
            }
        }
    }

    private fun inspectApk(apkPath: String): Map<String, Any?> {
        val file = File(apkPath)
        if (!file.exists() || !file.canRead()) {
            throw IllegalStateException("APK file not accessible: $apkPath")
        }

        val pkgInfo = getArchiveInfo(file)
        val appLabel = pkgInfo?.applicationInfo?.let { appInfo ->
            appInfo.sourceDir = file.absolutePath
            appInfo.publicSourceDir = file.absolutePath
            try {
                packageManager.getApplicationLabel(appInfo).toString()
            } catch (_: Exception) {
                file.nameWithoutExtension
            }
        } ?: file.nameWithoutExtension

        val certHashes = extractCertHashes(pkgInfo)
        val permissions = pkgInfo?.requestedPermissions?.toList()?.sorted() ?: emptyList()

        val domains = linkedSetOf<String>()
        val urls = linkedSetOf<String>()
        val entryStats = mutableMapOf<String, Int>()
        var totalEntries = 0
        var scannedEntries = 0

        ZipInputStream(BufferedInputStream(file.inputStream(), 64 * 1024)).use { zis ->
            var entry = zis.nextEntry
            while (entry != null) {
                totalEntries++
                val name = entry.name
                val lower = name.lowercase()

                val shouldScan = !entry.isDirectory && (
                    scannableExtensions.any { lower.endsWith(it) } ||
                    lower.startsWith("assets/") ||
                    lower.startsWith("res/")
                )

                if (shouldScan) {
                    val bytes = readEntryBounded(zis, maxBytes = 8 * 1024 * 1024)
                    if (bytes.isNotEmpty()) {
                        scannedEntries++
                        val foundInEntry = extractUrlsFromBytes(bytes, domains, urls)
                        if (foundInEntry > 0) {
                            val group = classifyEntryGroup(lower)
                            entryStats[group] = (entryStats[group] ?: 0) + foundInEntry
                        }
                    }
                }
                zis.closeEntry()
                entry = zis.nextEntry
            }
        }

        return mapOf(
            "fileName" to file.name,
            "fileSizeBytes" to file.length(),
            "packageName" to (pkgInfo?.packageName ?: "unknown"),
            "appLabel" to appLabel,
            "versionName" to (pkgInfo?.versionName ?: "unknown"),
            "versionCode" to getVersionCode(pkgInfo),
            "minSdk" to if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                pkgInfo?.applicationInfo?.minSdkVersion
            } else null,
            "targetSdk" to (pkgInfo?.applicationInfo?.targetSdkVersion),
            "totalEntries" to totalEntries,
            "scannedEntries" to scannedEntries,
            "certHashes" to certHashes,
            "permissions" to permissions,
            "domains" to domains.sorted(),
            "urls" to urls.sorted().take(500),
            "entryHitStats" to entryStats
        )
    }

    private fun getArchiveInfo(file: File): PackageInfo? {
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            PackageManager.GET_SIGNING_CERTIFICATES or PackageManager.GET_PERMISSIONS
        } else {
            @Suppress("DEPRECATION")
            PackageManager.GET_SIGNATURES or PackageManager.GET_PERMISSIONS
        }

        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            packageManager.getPackageArchiveInfo(
                file.absolutePath,
                PackageManager.PackageInfoFlags.of(flags.toLong())
            )
        } else {
            @Suppress("DEPRECATION")
            packageManager.getPackageArchiveInfo(file.absolutePath, flags)
        }
    }

    private fun getVersionCode(pkgInfo: PackageInfo?): Long {
        if (pkgInfo == null) return -1L
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            pkgInfo.longVersionCode
        } else {
            @Suppress("DEPRECATION")
            pkgInfo.versionCode.toLong()
        }
    }

    private fun extractCertHashes(pkgInfo: PackageInfo?): List<Map<String, String>> {
        if (pkgInfo == null) return emptyList()
        val certs = mutableListOf<ByteArray>()

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val signingInfo = pkgInfo.signingInfo
            if (signingInfo != null) {
                val signers = if (signingInfo.hasMultipleSigners()) {
                    signingInfo.apkContentsSigners
                } else {
                    signingInfo.signingCertificateHistory
                }
                signers?.forEach { certs.add(it.toByteArray()) }
            }
        } else {
            @Suppress("DEPRECATION")
            pkgInfo.signatures?.forEach { certs.add(it.toByteArray()) }
        }

        return certs.map { raw ->
            mapOf(
                "sha256" to digestHex(raw, "SHA-256"),
                "sha1" to digestHex(raw, "SHA-1")
            )
        }
    }

    private fun digestHex(data: ByteArray, algorithm: String): String {
        val md = MessageDigest.getInstance(algorithm)
        return md.digest(data).joinToString(":") { "%02X".format(it) }
    }

    private fun readEntryBounded(zis: ZipInputStream, maxBytes: Int): ByteArray {
        val buffer = ByteArray(16 * 1024)
        val out = ByteArrayOutputStream()
        var total = 0
        while (true) {
            val read = zis.read(buffer)
            if (read <= 0) break
            val allowed = minOf(read, maxBytes - total)
            if (allowed > 0) {
                out.write(buffer, 0, allowed)
                total += allowed
            }
            if (total >= maxBytes) break
        }
        return out.toByteArray()
    }

    private fun extractUrlsFromBytes(
        bytes: ByteArray,
        domains: LinkedHashSet<String>,
        urls: LinkedHashSet<String>
    ): Int {
        var hits = 0
        val utf8 = String(bytes, Charsets.UTF_8)
        val utf16 = String(bytes, Charsets.UTF_16LE)

        for (text in listOf(utf8, utf16)) {
            for (match in urlRegex.findAll(text)) {
                val clean = match.value.trimEnd('"', ',', '.', ';', ']', '}', ')')
                val host = extractHost(clean) ?: continue
                if (host in ignoredHosts) continue
                domains.add(host)
                if (urls.size < 500) urls.add(clean)
                hits++
            }
        }
        return hits
    }

    private fun extractHost(url: String): String? {
        val noScheme = url.substringAfter("://", "")
        if (noScheme.isEmpty()) return null
        val hostPort = noScheme.substringBefore("/").substringBefore("?").substringBefore("#")
        val host = hostPort.substringBefore(":").lowercase()
        return if (host.contains(".")) host else null
    }

    private fun classifyEntryGroup(lowerName: String): String = when {
        lowerName.endsWith(".dex") -> "DEX Code"
        lowerName.startsWith("res/") -> "Resources"
        lowerName.startsWith("assets/") -> "Assets"
        else -> "Other"
    }
}
