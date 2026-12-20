# PetConnect AI — R8 / ProGuard rules
# Keep Flutter engine and plugin reflection classes intact
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Keep flutter_local_notifications scheduled receivers & models
-keep class com.dexterous.** { *; }

# Keep Gson / serialized data models if referenced by native plugins
-keepattributes *Annotation*
-keepattributes Signature
-keepattributes Exceptions
-keepattributes InnerClasses

# Suppress benign warnings from optional transitive annotations
-dontwarn com.google.errorprone.annotations.**
-dontwarn javax.annotation.**
-dontwarn org.slf4j.**

# Suppress warnings for optional Play Core deferred-components classes referenced by Flutter engine
-dontwarn com.google.android.play.core.splitcompat.**
-dontwarn com.google.android.play.core.splitinstall.**
-dontwarn com.google.android.play.core.tasks.**
