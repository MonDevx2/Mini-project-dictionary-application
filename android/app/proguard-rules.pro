# ML Kit makes these by name, with the constructor that takes nothing. Without
# this rule R8 drops that constructor, and no picture can be read.
-keep class * implements com.google.firebase.components.ComponentRegistrar {
    public <init>();
}
