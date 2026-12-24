# OH Player — ProGuard / R8 keep rules for Release builds
-keep class com.ohplayer.app.** { *; }
-keep class io.flutter.** { *; }
-keep class com.alexmercerind.media_kit.** { *; }
-keep class com.alexmercerind.media_kit_video.** { *; }
-keep class com.sun.jna.** { *; }
-keep class net.java.dev.jna.** { *; }
-keep class androidx.biometric.** { *; }
-keep class org.sqlite.** { *; }
-keep class kotlin.Metadata { *; }

# Native plugin keep rules for Release R8 hardening
-keep class com.it_nomads.fluttersecurestorage.** { *; }
-keep class com.fluttercandies.photo_manager.** { *; }
-keep class io.flutter.plugins.localauth.** { *; }
-keep class studio.midoridesign.gal.** { *; }
-keep class dev.fluttercommunity.plus.** { *; }
-keep class com.mr.flutter.plugin.filepicker.** { *; }
-keep class com.kurenai7968.volume_controller.** { *; }
-keep class com.aaassseee.screen_brightness_android.** { *; }

-keepattributes *Annotation*, Signature, InnerClasses, EnclosingMethod
-keepclasseswithmembernames class * {
    native <methods>;
}
-dontwarn com.sun.jna.**
-dontwarn java.awt.**
-dontwarn com.google.android.play.core.**
