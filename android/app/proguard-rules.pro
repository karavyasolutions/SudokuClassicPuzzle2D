# Google Mobile Ads uses WorkManager, which builds its Room database by
# reflection (WorkDatabase_Impl). Keep those classes so R8 does not strip them.
-keep class androidx.work.** { *; }
-keep class * extends androidx.room.RoomDatabase { <init>(...); }
-keep class androidx.room.** { *; }
-keep class com.google.android.gms.ads.** { *; }
-dontwarn androidx.work.**
