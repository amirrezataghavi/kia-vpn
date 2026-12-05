package ir.kia.kia_vpn

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.VpnService

/** Reconnects after the phone starts, only when the user turned on "start with the system" and the VPN permission was already granted. */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent?) {
        if (intent?.action != Intent.ACTION_BOOT_COMPLETED) return
        val saved = ctx.getSharedPreferences("kia_boot", Context.MODE_PRIVATE).getString("request", null) ?: return
        if (VpnService.prepare(ctx) != null) return // permission not granted: nothing can start without the user
        val req = try { VpnRequest.fromJson(saved) } catch (_: Exception) { return }
        KiaVpnService.pending = req
        val i = Intent(ctx, KiaVpnService::class.java).setAction(KiaVpnService.ACTION_START)
        try {
            if (android.os.Build.VERSION.SDK_INT >= 26) ctx.startForegroundService(i) else ctx.startService(i)
        } catch (_: Exception) {}
    }
}
