# Keep NovaFiles JNI classes, callbacks, and constructors intact under R8 minification.
-keep class com.novafiles.nova_files.usb.UsbBlockCallback {
    public int readBlocks(long, byte[]);
    public int writeBlocks(long, byte[]);
    public void sync();
}

-keep class * implements com.novafiles.nova_files.usb.UsbBlockCallback {
    public int readBlocks(long, byte[]);
    public int writeBlocks(long, byte[]);
    public void sync();
}

-keep class com.novafiles.nova_files.usb.NtfsMountResult {
    public <init>(long, int, boolean, long, long, java.lang.String);
    <fields>;
}

-keep class com.novafiles.nova_files.usb.NtfsNativeEntry {
    public <init>(java.lang.String, boolean, boolean, boolean, long, long);
    <fields>;
}

-keep class com.novafiles.nova_files.usb.NtfsNativeBridge {
    native <methods>;
    public static ** native*(...);
}

# libaums reflection / file system creator classes
-keep class me.jahnen.libaums.core.fs.** { *; }
-keep class com.novafiles.nova_files.usb.NtfsFileSystemCreator { *; }
