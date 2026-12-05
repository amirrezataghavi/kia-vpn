# Native code (JNI) looks these up by name, so they must survive shrinking.
-keepclasseswithmembernames class * { native <methods>; }
-keep class hev.htproxy.** { *; }
-keep class de.blinkt.openvpn.** { *; }
-keep class net.openvpn.** { *; }
-keep class org.spongycastle.** { *; }
-keep class ir.kia.kia_vpn.** { *; }
-dontwarn org.**
-dontwarn de.blinkt.**
