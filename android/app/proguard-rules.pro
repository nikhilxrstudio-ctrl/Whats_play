# Flutter & Android Embedding
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.embedding.**

# WhatsPlay native components (Quick Settings Tile, MainActivity)
-keep class com.whatsplay.music.app.** { *; }

# Awesome Notifications
-keep class me.carda.awesome_notifications.** { *; }

# Audio Service & Just Audio
-keep class com.ryanheise.audioservice.** { *; }
-keep class com.ryanheise.just_audio.** { *; }

# Clarity
-keep class com.microsoft.clarity.** { *; }

# Gson / Protobuf / Reflection safety
-keepattributes *Annotation*
-keepattributes Signature
-keepattributes InnerClasses
-keepattributes EnclosingMethod
