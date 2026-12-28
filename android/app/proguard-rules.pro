# Only the bundled Latin ML Kit recognizer is on the classpath; the plugin
# still references the other script options at compile time.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# ML Kit discovers its components by reflectively instantiating every
# ComponentRegistrar. R8 strips their no-arg constructors without this.
-keep class * implements com.google.firebase.components.ComponentRegistrar {
    <init>(...);
}
