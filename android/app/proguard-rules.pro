# Flutter/Firebase ProGuard Rules
-keep class com.google.firebase.** { *; }
-keep class com.google.android.gms.** { *; }

# Keep Flutter methods
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.embedding.engine.deferredcomponents.**
-dontwarn com.google.android.play.core.**

# Square OkHttp/Okio
-dontwarn okio.**
-dontwarn javax.annotation.**
-keepnames class okhttp3.** { *; }
-keep class okhttp3.** { *; }
-keepnames class okio.** { *; }
-keep class okio.** { *; }

# Keep native methods
-keepclasseswithmembernames class * {
    native <methods>;
}

# Gson
-keepattributes Signature
-keepattributes *Annotation*
-dontwarn sun.misc.**
-dontwarn com.google.gson.**
-keep class com.google.gson.stream.** { *; }
-keep class com.google.gson.** { *; }
-keep class com.google.gson.internal.bind.** { *; }

# Midtrans SDK
-keep class com.midtrans.** { *; }
-keep interface com.midtrans.** { *; }
-keepclassmembers class com.midtrans.** { *; }
-dontwarn com.midtrans.**
