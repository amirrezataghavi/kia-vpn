package ir.kia.kia_vpn

import de.blinkt.openvpn.core.ICSOpenVPNApplication

/** The OpenVPN core needs its notification channels and status listener set up once per process. */
class KiaApplication : ICSOpenVPNApplication()
