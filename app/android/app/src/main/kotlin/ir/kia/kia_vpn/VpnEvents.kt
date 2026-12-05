package ir.kia.kia_vpn

import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel

/** One place that pushes connection events to Dart. Safe to call from any thread. */
object VpnEvents : EventChannel.StreamHandler {
    private var sink: EventChannel.EventSink? = null
    private val main = Handler(Looper.getMainLooper())
    @Volatile var last: Map<String, Any?> = mapOf("status" to "disconnected")

    override fun onListen(args: Any?, s: EventChannel.EventSink?) { sink = s; s?.success(last) }
    override fun onCancel(args: Any?) { sink = null }

    private fun push(m: Map<String, Any?>) { main.post { sink?.success(m) } }

    fun status(s: String, error: String? = null) {
        val m = mapOf("status" to s, "error" to error)
        last = m
        push(m)
    }

    fun stats(downBps: Long, upBps: Long, totalDown: Long, totalUp: Long, elapsedMs: Long) =
        push(mapOf("status" to "connected", "down" to downBps, "up" to upBps, "totalDown" to totalDown, "totalUp" to totalUp, "elapsedMs" to elapsedMs))
}
