package ir.kia.kia_vpn

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.ServiceConnection
import android.os.IBinder
import de.blinkt.openvpn.VpnProfile
import de.blinkt.openvpn.core.ConfigParser
import de.blinkt.openvpn.core.ConnectionStatus
import de.blinkt.openvpn.core.IOpenVPNServiceInternal
import de.blinkt.openvpn.core.OpenVPNService
import de.blinkt.openvpn.core.ProfileManager
import de.blinkt.openvpn.core.VPNLaunchHelper
import de.blinkt.openvpn.core.VpnStatus
import java.io.StringReader

/** Runs an .ovpn profile with the embedded OpenVPN core (ics-openvpn) and reports its state through [VpnEvents]. */
object OpenVpnBridge : VpnStatus.StateListener, VpnStatus.ByteCountListener {
    private var registered = false
    @Volatile private var wanted = false
    @Volatile private var t0 = 0L

    /** Throws with a readable message when the profile cannot be read. */
    fun start(ctx: Context, config: String, mode: String, apps: List<String>, user: String?, pass: String?, killSwitch: Boolean = false, dnsLeak: Boolean = true) {
        val profile: VpnProfile = try {
            val p = ConfigParser()
            p.parseConfig(StringReader(config))
            p.convertProfile()
        } catch (e: Exception) {
            throw IllegalArgumentException("فایل .ovpn خوانده نشد: ${e.message}")
        }
        profile.mName = "Kia VPN"
        if (!user.isNullOrEmpty()) { profile.mUsername = user; profile.mPassword = pass ?: "" }
        profile.mAllowedAppsVpn = HashSet(if (mode == "all") emptyList() else apps)
        profile.mAllowedAppsVpnAreDisallowed = mode != "only"
        // kill switch: keep the tunnel (and so the block on direct traffic) up while the link is being re-established
        profile.mPersistTun = killSwitch
        // leak protection: no traffic may use an address family the VPN does not carry (IPv6 would bypass it)
        profile.mBlockUnusedAddressFamilies = dnsLeak

        if (!registered) {
            VpnStatus.addStateListener(this)
            VpnStatus.addByteCountListener(this)
            registered = true
        }
        wanted = true
        t0 = System.currentTimeMillis()
        VpnEvents.status("connecting")
        ProfileManager.setTemporaryProfile(ctx, profile)
        VPNLaunchHelper.startOpenVpn(profile, ctx, "Kia VPN", true)
    }

    fun stop(ctx: Context, quiet: Boolean = false) {
        wanted = false
        val conn = object : ServiceConnection {
            override fun onServiceConnected(n: ComponentName?, b: IBinder?) {
                try { IOpenVPNServiceInternal.Stub.asInterface(b).stopVPN(false) } catch (_: Exception) {}
                try { ctx.unbindService(this) } catch (_: Exception) {}
            }
            override fun onServiceDisconnected(n: ComponentName?) {}
        }
        val i = Intent(ctx, OpenVPNService::class.java).setAction(OpenVPNService.START_SERVICE)
        // the service may not be running; then there is nothing to stop
        val bound = try { ctx.bindService(i, conn, 0) } catch (_: Exception) { false }
        if (!bound && !quiet) VpnEvents.status("disconnected")
    }

    override fun setConnectedVPN(uuid: String?) {}

    override fun updateState(state: String?, logmessage: String?, localizedResId: Int, level: ConnectionStatus?, intent: Intent?) {
        when (level) {
            ConnectionStatus.LEVEL_CONNECTED -> { t0 = System.currentTimeMillis(); VpnEvents.status("connected") }
            ConnectionStatus.LEVEL_AUTH_FAILED -> { wanted = false; VpnEvents.status("failed", "نام کاربری یا رمز درست نیست، یا گواهی پذیرفته نشد") }
            ConnectionStatus.LEVEL_NOTCONNECTED ->
                if (wanted && state == "EXITING") { wanted = false; VpnEvents.status("failed", logmessage ?: "اتصال قطع شد") }
                else if (!wanted) VpnEvents.status("disconnected")
            ConnectionStatus.LEVEL_CONNECTING_SERVER_REPLIED,
            ConnectionStatus.LEVEL_CONNECTING_NO_SERVER_REPLY_YET,
            ConnectionStatus.LEVEL_NONETWORK,
            ConnectionStatus.LEVEL_START,
            ConnectionStatus.LEVEL_WAITING_FOR_USER_INPUT -> if (wanted) VpnEvents.status("connecting")
            else -> {}
        }
    }

    override fun updateByteCount(inBytes: Long, outBytes: Long, diffIn: Long, diffOut: Long) {
        if (!wanted) return
        VpnEvents.stats(diffIn, diffOut, inBytes, outBytes, System.currentTimeMillis() - t0)
    }
}
