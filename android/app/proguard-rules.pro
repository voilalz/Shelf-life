# The ML Kit text recognition plugin refers to the options class of every
# script, but only the Latin and Chinese models are bundled. The others are
# left out on purpose, so R8 should not fail on them.
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
