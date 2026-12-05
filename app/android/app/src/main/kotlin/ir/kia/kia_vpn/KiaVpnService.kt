package ir.kia.kia_vpn

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.net.VpnService
import android.os.Build
import android.os.ParcelFileDescriptor
import hev.htproxy.TProxyService
import java.io.File
import java.net.InetSocketAddress
import java.net.Socket
import kotlin.concurrent.thread

/** What the Dart side sends when connecting. */
data class VpnRequest(
    val singBoxJson: String,
    val socksPort: Int,
    val mode: String,            // "all" | "only" | "except"
    val apps: List<String>,
    val dns: String,
    val killSwitch: Boolean,
    val dnsLeak: Boolean,
) {
    companion object {
        fun fromJson(t: String): VpnRequest {
            val j = org.json.JSONObject(t)
            return VpnRequest(
                singBoxJson = j.getString("config"), socksPort = j.getInt("port"), mode = j.getString("mode"),
                apps = j.getJSONArray("apps").let { a -> (0 until a.length()).map { a.getString(it) } },
                dns = j.getString("dns"), killSwitch = j.getBoolean("killSwitch"), dnsLeak = j.getBoolean("dnsLeak"),
            )
        }

        fun fromMap(m: Map<*, *>) = VpnRequest(
            singBoxJson = m["config"] as String,
            socksPort = (m["port"] as Number).toInt(),
            mode = m["mode"] as String,
            apps = (m["apps"] as? List<*>)?.map { it.toString() } ?: emptyList(),
            dns = (m["dns"] as? String)?.ifBlank { null } ?: "1.1.1.1",
            killSwitch = m["killSwitch"] == true,
            dnsLeak = m["dnsLeak"] != false,
        )
    }

    fun toJson(): String = org.json.JSONObject()
        .put("config", singBoxJson).put("port", socksPort).put("mode", mode).put("apps", org.json.JSONArray(apps))
        .put("dns", dns).put("killSwitch", killSwitch).put("dnsLeak", dnsLeak).toString()
}

/**
 * The VPN itself: an Android VpnService owns the TUN device; hev-socks5-tunnel forwards the TUN to a local SOCKS port;
 * the sing-box core (a bundled executable) listens on that port and talks to the user's server.
 * The app's own traffic is excluded from the VPN so the core never loops through its own tunnel.
 */
class KiaVpnService : VpnService() {
    companion object {
        const val ACTION_START = "ir.kia.kia_vpn.START"
        const val ACTION_STOP = "ir.kia.kia_vpn.STOP"
        @Volatile var pending: VpnRequest? = null
        @Volatile var running = false
    }

    private var tun: ParcelFileDescriptor? = null
    private var core: Process? = null
    private var statsThread: Thread? = null
    private var request: VpnRequest? = null
    @Volatile private var stopping = false

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> { shutdown("disconnected"); return START_NOT_STICKY }
            ACTION_START -> {
                val req = pending
                if (req == null) { VpnEvents.status("failed", error = "درخواست اتصال خالی بود"); stopSelf(); return START_NOT_STICKY }
                pending = null
                startForegroundCompat()
                thread(name = "kia-vpn-start") { start(req) }
            }
        }
        return START_NOT_STICKY
    }

    private fun start(req: VpnRequest) {
        request = req
        stopping = false
        VpnEvents.status("connecting")
        try {
            val exe = File(applicationInfo.nativeLibraryDir, "libsingbox.so")
            if (!exe.exists()) throw IllegalStateException("هسته‌ی اتصال در این نسخه‌ی اپ برای معماری این گوشی نیست")
            val cfg = File(filesDir, "singbox.json").apply { writeText(req.singBoxJson) }
            val log = File(filesDir, "singbox.log").apply { writeText("") }
            core = ProcessBuilder(exe.absolutePath, "run", "-c", cfg.absolutePath, "-D", filesDir.absolutePath)
                .directory(filesDir).redirectErrorStream(true).redirectOutput(log).start()
            if (!waitPort(req.socksPort, 8000)) {
                val why = runCatching { log.readText().takeLast(600) }.getOrDefault("")
                throw IllegalStateException("هسته‌ی اتصال بالا نیامد. " + why.lines().lastOrNull { it.isNotBlank() }.orEmpty())
            }
            tun = buildTun(req) ?: throw IllegalStateException("دسترسی VPN داده نشد")
            val yaml = File(filesDir, "tproxy.yml").apply {
                writeText(
                    "tunnel:\n  mtu: 8500\n  ipv4: 198.18.0.1\n  ipv6: 'fc00::1'\n" +
                        "socks5:\n  port: ${req.socksPort}\n  address: 127.0.0.1\n  udp: 'udp'\n" +
                        "misc:\n  log-level: warn\n"
                )
            }
            if (!TProxyService.TProxyStartService(yaml.absolutePath, tun!!.fd)) throw IllegalStateException("تبدیل تونل راه نیفتاد")
            running = true
            val t0 = System.currentTimeMillis()
            VpnEvents.status("connected")
            statsLoop(t0)
        } catch (e: Throwable) {
            shutdown("failed", e.message ?: e.toString())
        }
    }

    private fun buildTun(req: VpnRequest): ParcelFileDescriptor? {
        val b = Builder().setSession("Kia VPN").setMtu(8500)
            .addAddress("198.18.0.1", 32).addAddress("fc00::1", 128)
            .addRoute("0.0.0.0", 0).addRoute("::", 0)
            .addDnsServer(req.dns)
        runCatching { b.setMetered(false) }
        when (req.mode) {
            "only" -> req.apps.forEach { runCatching { b.addAllowedApplication(it) } }
            "except" -> { runCatching { b.addDisallowedApplication(packageName) }; req.apps.forEach { runCatching { b.addDisallowedApplication(it) } } }
            else -> runCatching { b.addDisallowedApplication(packageName) }
        }
        return b.establish()
    }

    private fun statsLoop(t0: Long) {
        var lastTx = 0L; var lastRx = 0L
        statsThread = thread(name = "kia-vpn-stats") {
            while (!stopping) {
                Thread.sleep(1000)
                val c = core
                if (c == null || !c.isAlive) {
                    if (!stopping) {
                        // the core died: with the kill switch the tunnel stays up (traffic is dropped) until the user disconnects
                        if (request?.killSwitch == true) { VpnEvents.status("failed", error = "اتصال قطع شد؛ کیل‌سوییچ اینترنت را بسته نگه داشته است") ; return@thread }
                        shutdown("failed", "هسته‌ی اتصال متوقف شد")
                    }
                    return@thread
                }
                val s = runCatching { TProxyService.TProxyGetStats() }.getOrNull() ?: continue
                if (s.size < 4) continue
                val tx = s[1]; val rx = s[3]
                VpnEvents.stats(rx - lastRx, tx - lastTx, rx, tx, System.currentTimeMillis() - t0)
                lastTx = tx; lastRx = rx
            }
        }
    }

    private fun waitPort(port: Int, ms: Long): Boolean {
        val end = System.currentTimeMillis() + ms
        while (System.currentTimeMillis() < end) {
            if (core?.isAlive == false) return false
            try { Socket().use { it.connect(InetSocketAddress("127.0.0.1", port), 300) }; return true } catch (_: Exception) { Thread.sleep(250) }
        }
        return false
    }

    private fun shutdown(status: String, error: String? = null) {
        if (stopping && status == "disconnected") return
        stopping = true
        running = false
        runCatching { TProxyService.TProxyStopService() }
        runCatching { core?.destroy(); core?.waitFor() }
        core = null
        runCatching { tun?.close() }
        tun = null
        VpnEvents.status(status, error = error)
        if (Build.VERSION.SDK_INT >= 24) stopForeground(STOP_FOREGROUND_REMOVE) else @Suppress("DEPRECATION") stopForeground(true)
        stopSelf()
    }

    override fun onRevoke() { shutdown("disconnected") }
    override fun onDestroy() { if (!stopping) shutdown("disconnected"); super.onDestroy() }

    private fun startForegroundCompat() {
        val id = "kia_vpn"
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= 26) nm.createNotificationChannel(NotificationChannel(id, "Kia VPN", NotificationManager.IMPORTANCE_LOW))
        val open = PendingIntent.getActivity(this, 0, Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE)
        val n = (if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, id) else @Suppress("DEPRECATION") Notification.Builder(this))
            .setContentTitle("Kia VPN").setContentText("متصل است").setSmallIcon(android.R.drawable.ic_lock_lock)
            .setContentIntent(open).setOngoing(true).build()
        if (Build.VERSION.SDK_INT >= 34) startForeground(1, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE) else startForeground(1, n)
    }
}
