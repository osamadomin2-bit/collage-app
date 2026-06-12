# ProGuard rules for common Flutter plugins

# Syncfusion
-keep class com.syncfusion.** { *; }

# Lucide Icons (if needed)
-keep class com.lucide.icons.** { *; }

# Jitsi Meet SDK
-keep class org.jitsi.meet.** { *; }
-keep class org.jitsi.meet.sdk.** { *; }
-keep class org.webrtc.** { *; }
-keep class com.facebook.react.** { *; }
-keep class com.facebook.jni.** { *; }
-keep class com.horcrux.svg.** { *; }
-dontwarn org.chromium.build.BuildHooksAndroid
-dontwarn com.facebook.react.**
