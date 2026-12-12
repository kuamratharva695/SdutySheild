# Keep Android native bridge and blocking components for reflection and manifest launch.
-keep class com.studyshield.app.MainActivity { *; }
-keep class com.studyshield.app.Store { *; }
-keep class com.studyshield.app.StudyShieldAccessibilityService { *; }
-keep class com.studyshield.app.StudyShieldForegroundService { *; }
-keep class com.studyshield.app.StudyShieldBootReceiver { *; }
-keep class com.studyshield.app.BlockOverlayActivity { *; }
-keep class com.studyshield.app.StudyShieldNotificationListener { *; }
-keep class com.studyshield.app.StudyShieldDeviceAdmin { *; }
-keep class com.studyshield.app.AppMonitorFallbackWorker { *; }

# Keep AndroidX and Flutter plugin/engine bridge classes under R8.
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class androidx.work.** { *; }

# The app does not use Play deferred components; suppress optional Play Core references.
-dontwarn com.google.android.play.core.**
