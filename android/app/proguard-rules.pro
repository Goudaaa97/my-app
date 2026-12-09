# Keep the Flutter engine entry points.
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
# Health Connect client is used through reflection-free generated code, but keep it safe.
-keep class androidx.health.** { *; }
-dontwarn androidx.health.**
-dontwarn io.flutter.embedding.**
