# MapLibre implements this interface through Dart JNI at runtime. R8 cannot
# discover that implementation and otherwise removes its getView/lifecycle
# methods, causing a blank map and PlatformViewsController NullPointerException
# in release builds. Keep the exact interface looked up by the JNI bindings.
-keep interface io.flutter.plugin.platform.PlatformView { *; }
