# Proguard rules for tflite_flutter and TensorFlow Lite

# Keep all TensorFlow Lite classes
-keep class org.tensorflow.lite.** { *; }

# Do not warn about missing GPU delegate classes if they are not included in dependencies
-dontwarn org.tensorflow.lite.gpu.**
-dontwarn org.tensorflow.lite.**
