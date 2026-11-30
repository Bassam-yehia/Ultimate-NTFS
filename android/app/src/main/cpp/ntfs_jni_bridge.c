#include <jni.h>
#include <stdlib.h>
#include <string.h>

#include "ntfs_volume_engine.h"

typedef struct JniBlockContext {
    JavaVM *jvm;
    jobject callback_global;
    jmethodID read_mid;
    jmethodID write_mid;
    jmethodID sync_mid;
} JniBlockContext;

static JNIEnv *attach_env(JavaVM *jvm, int *did_attach) {
    JNIEnv *env = NULL;
    *did_attach = 0;
    if ((*jvm)->GetEnv(jvm, (void **)&env, JNI_VERSION_1_6) == JNI_EDETACHED) {
        if ((*jvm)->AttachCurrentThread(jvm, &env, NULL) == JNI_OK) {
            *did_attach = 1;
        }
    }
    return env;
}

static int jni_block_read(void *ctx_ptr, int64_t offset, int32_t length, uint8_t *dst) {
    JniBlockContext *ctx = (JniBlockContext *)ctx_ptr;
    int attached = 0;
    JNIEnv *env = attach_env(ctx->jvm, &attached);
    if (!env) return -1;

    if ((*env)->PushLocalFrame(env, 8) < 0) return -1;
    jbyteArray buf = (*env)->NewByteArray(env, length);
    if (!buf) {
        (*env)->PopLocalFrame(env, NULL);
        return -1;
    }
    jint rc = (*env)->CallIntMethod(env, ctx->callback_global, ctx->read_mid, (jlong)offset, buf);
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
        rc = -1;
    }
    if (rc >= 0) {
        (*env)->GetByteArrayRegion(env, buf, 0, length, (jbyte *)dst);
    }
    (*env)->PopLocalFrame(env, NULL);
    return rc >= 0 ? 0 : -1;
}

static int jni_block_write(void *ctx_ptr, int64_t offset, int32_t length, const uint8_t *src) {
    JniBlockContext *ctx = (JniBlockContext *)ctx_ptr;
    int attached = 0;
    JNIEnv *env = attach_env(ctx->jvm, &attached);
    if (!env) return -1;

    if ((*env)->PushLocalFrame(env, 8) < 0) return -1;
    jbyteArray buf = (*env)->NewByteArray(env, length);
    if (!buf) {
        (*env)->PopLocalFrame(env, NULL);
        return -1;
    }
    (*env)->SetByteArrayRegion(env, buf, 0, length, (const jbyte *)src);
    jint rc = (*env)->CallIntMethod(env, ctx->callback_global, ctx->write_mid, (jlong)offset, buf);
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
        rc = -1;
    }
    (*env)->PopLocalFrame(env, NULL);
    return rc >= 0 ? 0 : -1;
}

static int jni_block_sync(void *ctx_ptr) {
    JniBlockContext *ctx = (JniBlockContext *)ctx_ptr;
    int attached = 0;
    JNIEnv *env = attach_env(ctx->jvm, &attached);
    if (!env) return -1;
    (*env)->CallVoidMethod(env, ctx->callback_global, ctx->sync_mid);
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
        return -1;
    }
    return 0;
}

typedef struct NativeHandleWrapper {
    NovaNtfsVolume *vol;
    JniBlockContext *jni_ctx;
} NativeHandleWrapper;

static jstring make_jstring(JNIEnv *env, const char *s) {
    return (*env)->NewStringUTF(env, s ? s : "");
}

JNIEXPORT jobject JNICALL
Java_com_novafiles_nova_1files_usb_NtfsNativeBridge_nativeMount(
        JNIEnv *env, jclass clazz, jobject block_callback, jint sector_size,
        jlong total_bytes, jboolean force_rw) {
    (void)clazz;
    JniBlockContext *ctx = (JniBlockContext *)calloc(1, sizeof(JniBlockContext));
    if (!ctx) return NULL;

    (*env)->GetJavaVM(env, &ctx->jvm);
    ctx->callback_global = (*env)->NewGlobalRef(env, block_callback);
    jclass cb_cls = (*env)->GetObjectClass(env, block_callback);
    ctx->read_mid = (*env)->GetMethodID(env, cb_cls, "readBlocks", "(J[B)I");
    ctx->write_mid = (*env)->GetMethodID(env, cb_cls, "writeBlocks", "(J[B)I");
    ctx->sync_mid = (*env)->GetMethodID(env, cb_cls, "sync", "()V");
    (*env)->DeleteLocalRef(env, cb_cls);

    NovaBlockOps ops = {
        .user_ctx = ctx,
        .sector_size = (int32_t)sector_size,
        .total_bytes = (int64_t)total_bytes,
        .read_fn = jni_block_read,
        .write_fn = jni_block_write,
        .sync_fn = jni_block_sync,
    };

    NovaNtfsMountInfo info;
    NovaNtfsVolume *vol = nova_ntfs_mount(&ops, force_rw ? 1 : 0, &info);

    jclass result_cls = (*env)->FindClass(env, "com/novafiles/nova_files/usb/NtfsMountResult");
    jmethodID ctor = (*env)->GetMethodID(
            env, result_cls, "<init>", "(JIZJJLjava/lang/String;ILjava/lang/String;)V");

    if (!vol) {
        (*env)->DeleteGlobalRef(env, ctx->callback_global);
        free(ctx);
        return (*env)->NewObject(env, result_cls, ctor, (jlong)0, (jint)info.status,
                JNI_FALSE, (jlong)0, (jlong)0, make_jstring(env, ""),
                (jint)info.health_code, make_jstring(env, info.diagnostic));
    }

    NativeHandleWrapper *wrapper = (NativeHandleWrapper *)calloc(1, sizeof(NativeHandleWrapper));
    wrapper->vol = vol;
    wrapper->jni_ctx = ctx;

    return (*env)->NewObject(env, result_cls, ctor, (jlong)(intptr_t)wrapper,
            (jint)info.status, info.is_read_only ? JNI_TRUE : JNI_FALSE,
            (jlong)info.total_bytes, (jlong)info.free_bytes,
            make_jstring(env, info.volume_label),
            (jint)info.health_code, make_jstring(env, info.diagnostic));
}

JNIEXPORT jint JNICALL
Java_com_novafiles_nova_1files_usb_NtfsNativeBridge_nativeUnmount(
        JNIEnv *env, jclass clazz, jlong handle_ptr) {
    (void)clazz;
    NativeHandleWrapper *wrapper = (NativeHandleWrapper *)(intptr_t)handle_ptr;
    if (!wrapper) return 0;
    int rc = nova_ntfs_unmount(wrapper->vol);
    if (wrapper->jni_ctx) {
        if (wrapper->jni_ctx->callback_global) {
            (*env)->DeleteGlobalRef(env, wrapper->jni_ctx->callback_global);
        }
        free(wrapper->jni_ctx);
    }
    free(wrapper);
    return (jint)rc;
}

JNIEXPORT jint JNICALL
Java_com_novafiles_nova_1files_usb_NtfsNativeBridge_nativeSync(
        JNIEnv *env, jclass clazz, jlong handle_ptr) {
    (void)env;
    (void)clazz;
    NativeHandleWrapper *wrapper = (NativeHandleWrapper *)(intptr_t)handle_ptr;
    if (!wrapper || !wrapper->vol) return -22;
    return (jint)nova_ntfs_sync(wrapper->vol);
}

JNIEXPORT jlongArray JNICALL
Java_com_novafiles_nova_1files_usb_NtfsNativeBridge_nativeGetStats(
        JNIEnv *env, jclass clazz, jlong handle_ptr) {
    (void)clazz;
    NativeHandleWrapper *wrapper = (NativeHandleWrapper *)(intptr_t)handle_ptr;
    if (!wrapper || !wrapper->vol) return NULL;
    int64_t total = 0, free_bytes = 0;
    if (nova_ntfs_refresh_stats(wrapper->vol, &total, &free_bytes) != 0) return NULL;
    jlongArray arr = (*env)->NewLongArray(env, 2);
    jlong vals[2] = { (jlong)total, (jlong)free_bytes };
    (*env)->SetLongArrayRegion(env, arr, 0, 2, vals);
    return arr;
}

JNIEXPORT jobjectArray JNICALL
Java_com_novafiles_nova_1files_usb_NtfsNativeBridge_nativeListDir(
        JNIEnv *env, jclass clazz, jlong handle_ptr, jstring path_j, jboolean include_hidden) {
    (void)clazz;
    NativeHandleWrapper *wrapper = (NativeHandleWrapper *)(intptr_t)handle_ptr;
    if (!wrapper || !wrapper->vol) return NULL;
    const char *path = (*env)->GetStringUTFChars(env, path_j, NULL);
    NovaNtfsDirList list;
    int rc = nova_ntfs_list_dir(wrapper->vol, path, include_hidden ? 1 : 0, &list);
    (*env)->ReleaseStringUTFChars(env, path_j, path);
    if (rc != 0) return NULL;

    jclass entry_cls = (*env)->FindClass(env, "com/novafiles/nova_files/usb/NtfsNativeEntry");
    jmethodID ctor = (*env)->GetMethodID(env, entry_cls, "<init>", "(Ljava/lang/String;ZZZJJ)V");
    jobjectArray arr = (*env)->NewObjectArray(env, list.count, entry_cls, NULL);

    for (int i = 0; i < list.count; i++) {
        NovaNtfsEntry *e = &list.items[i];
        jstring jname = make_jstring(env, e->name);
        jobject obj = (*env)->NewObject(env, entry_cls, ctor, jname,
                e->is_directory ? JNI_TRUE : JNI_FALSE,
                e->is_hidden ? JNI_TRUE : JNI_FALSE,
                e->is_read_only ? JNI_TRUE : JNI_FALSE,
                (jlong)e->size_bytes, (jlong)e->modified_ms);
        (*env)->SetObjectArrayElement(env, arr, i, obj);
        (*env)->DeleteLocalRef(env, jname);
        (*env)->DeleteLocalRef(env, obj);
    }
    nova_ntfs_free_dir_list(&list);
    return arr;
}

JNIEXPORT jobject JNICALL
Java_com_novafiles_nova_1files_usb_NtfsNativeBridge_nativeStat(
        JNIEnv *env, jclass clazz, jlong handle_ptr, jstring path_j) {
    (void)clazz;
    NativeHandleWrapper *wrapper = (NativeHandleWrapper *)(intptr_t)handle_ptr;
    if (!wrapper || !wrapper->vol) return NULL;
    const char *path = (*env)->GetStringUTFChars(env, path_j, NULL);
    NovaNtfsEntry e;
    int rc = nova_ntfs_stat(wrapper->vol, path, &e);
    (*env)->ReleaseStringUTFChars(env, path_j, path);
    if (rc != 0) return NULL;

    jclass entry_cls = (*env)->FindClass(env, "com/novafiles/nova_files/usb/NtfsNativeEntry");
    jmethodID ctor = (*env)->GetMethodID(env, entry_cls, "<init>", "(Ljava/lang/String;ZZZJJ)V");
    jstring jname = make_jstring(env, e.name);
    jobject obj = (*env)->NewObject(env, entry_cls, ctor, jname,
            e.is_directory ? JNI_TRUE : JNI_FALSE,
            e.is_hidden ? JNI_TRUE : JNI_FALSE,
            e.is_read_only ? JNI_TRUE : JNI_FALSE,
            (jlong)e.size_bytes, (jlong)e.modified_ms);
    (*env)->DeleteLocalRef(env, jname);
    return obj;
}

JNIEXPORT jint JNICALL
Java_com_novafiles_nova_1files_usb_NtfsNativeBridge_nativeCreateDir(
        JNIEnv *env, jclass clazz, jlong handle_ptr, jstring parent_j, jstring name_j) {
    (void)clazz;
    NativeHandleWrapper *wrapper = (NativeHandleWrapper *)(intptr_t)handle_ptr;
    if (!wrapper || !wrapper->vol) return -1;
    const char *parent = (*env)->GetStringUTFChars(env, parent_j, NULL);
    const char *name = (*env)->GetStringUTFChars(env, name_j, NULL);
    int rc = nova_ntfs_create_dir(wrapper->vol, parent, name, NULL);
    (*env)->ReleaseStringUTFChars(env, parent_j, parent);
    (*env)->ReleaseStringUTFChars(env, name_j, name);
    return (jint)rc;
}

JNIEXPORT jint JNICALL
Java_com_novafiles_nova_1files_usb_NtfsNativeBridge_nativeCreateFile(
        JNIEnv *env, jclass clazz, jlong handle_ptr, jstring parent_j, jstring name_j) {
    (void)clazz;
    NativeHandleWrapper *wrapper = (NativeHandleWrapper *)(intptr_t)handle_ptr;
    if (!wrapper || !wrapper->vol) return -1;
    const char *parent = (*env)->GetStringUTFChars(env, parent_j, NULL);
    const char *name = (*env)->GetStringUTFChars(env, name_j, NULL);
    int rc = nova_ntfs_create_file(wrapper->vol, parent, name, NULL);
    (*env)->ReleaseStringUTFChars(env, parent_j, parent);
    (*env)->ReleaseStringUTFChars(env, name_j, name);
    return (jint)rc;
}

JNIEXPORT jbyteArray JNICALL
Java_com_novafiles_nova_1files_usb_NtfsNativeBridge_nativeReadFile(
        JNIEnv *env, jclass clazz, jlong handle_ptr, jstring path_j, jlong offset, jint length) {
    (void)clazz;
    NativeHandleWrapper *wrapper = (NativeHandleWrapper *)(intptr_t)handle_ptr;
    if (!wrapper || !wrapper->vol || length <= 0) return (*env)->NewByteArray(env, 0);
    uint8_t *tmp = (uint8_t *)malloc((size_t)length);
    if (!tmp) return NULL;
    const char *path = (*env)->GetStringUTFChars(env, path_j, NULL);
    int64_t r = nova_ntfs_read_file(wrapper->vol, path, (int64_t)offset, (int32_t)length, tmp);
    (*env)->ReleaseStringUTFChars(env, path_j, path);
    if (r < 0) {
        free(tmp);
        return NULL;
    }
    jbyteArray out = (*env)->NewByteArray(env, (jsize)r);
    if (out && r > 0) {
        (*env)->SetByteArrayRegion(env, out, 0, (jsize)r, (const jbyte *)tmp);
    }
    free(tmp);
    return out;
}

JNIEXPORT jlong JNICALL
Java_com_novafiles_nova_1files_usb_NtfsNativeBridge_nativeWriteFile(
        JNIEnv *env, jclass clazz, jlong handle_ptr, jstring path_j, jlong offset, jbyteArray data_j) {
    (void)clazz;
    NativeHandleWrapper *wrapper = (NativeHandleWrapper *)(intptr_t)handle_ptr;
    if (!wrapper || !wrapper->vol || !data_j) return -1;
    jsize len = (*env)->GetArrayLength(env, data_j);
    if (len == 0) return 0;
    jbyte *bytes = (*env)->GetByteArrayElements(env, data_j, NULL);
    const char *path = (*env)->GetStringUTFChars(env, path_j, NULL);
    int64_t w = nova_ntfs_write_file(wrapper->vol, path, (int64_t)offset, (int32_t)len, (const uint8_t *)bytes);
    (*env)->ReleaseStringUTFChars(env, path_j, path);
    (*env)->ReleaseByteArrayElements(env, data_j, bytes, JNI_ABORT);
    return (jlong)w;
}

JNIEXPORT jint JNICALL
Java_com_novafiles_nova_1files_usb_NtfsNativeBridge_nativeTruncate(
        JNIEnv *env, jclass clazz, jlong handle_ptr, jstring path_j, jlong new_size) {
    (void)clazz;
    NativeHandleWrapper *wrapper = (NativeHandleWrapper *)(intptr_t)handle_ptr;
    if (!wrapper || !wrapper->vol) return -1;
    const char *path = (*env)->GetStringUTFChars(env, path_j, NULL);
    int rc = nova_ntfs_truncate_file(wrapper->vol, path, (int64_t)new_size);
    (*env)->ReleaseStringUTFChars(env, path_j, path);
    return (jint)rc;
}

JNIEXPORT jint JNICALL
Java_com_novafiles_nova_1files_usb_NtfsNativeBridge_nativeSetMtime(
        JNIEnv *env, jclass clazz, jlong handle_ptr, jstring path_j, jlong modified_ms) {
    (void)clazz;
    NativeHandleWrapper *wrapper = (NativeHandleWrapper *)(intptr_t)handle_ptr;
    if (!wrapper || !wrapper->vol) return -1;
    const char *path = (*env)->GetStringUTFChars(env, path_j, NULL);
    int rc = nova_ntfs_set_mtime(wrapper->vol, path, (int64_t)modified_ms);
    (*env)->ReleaseStringUTFChars(env, path_j, path);
    return (jint)rc;
}

JNIEXPORT jint JNICALL
Java_com_novafiles_nova_1files_usb_NtfsNativeBridge_nativeRenameOrMove(
        JNIEnv *env, jclass clazz, jlong handle_ptr, jstring src_j, jstring dst_parent_j, jstring new_name_j) {
    (void)clazz;
    NativeHandleWrapper *wrapper = (NativeHandleWrapper *)(intptr_t)handle_ptr;
    if (!wrapper || !wrapper->vol) return -1;
    const char *src = (*env)->GetStringUTFChars(env, src_j, NULL);
    const char *dst_parent = (*env)->GetStringUTFChars(env, dst_parent_j, NULL);
    const char *new_name = (*env)->GetStringUTFChars(env, new_name_j, NULL);
    int rc = nova_ntfs_rename_or_move(wrapper->vol, src, dst_parent, new_name);
    (*env)->ReleaseStringUTFChars(env, src_j, src);
    (*env)->ReleaseStringUTFChars(env, dst_parent_j, dst_parent);
    (*env)->ReleaseStringUTFChars(env, new_name_j, new_name);
    return (jint)rc;
}

JNIEXPORT jint JNICALL
Java_com_novafiles_nova_1files_usb_NtfsNativeBridge_nativeDelete(
        JNIEnv *env, jclass clazz, jlong handle_ptr, jstring path_j) {
    (void)clazz;
    NativeHandleWrapper *wrapper = (NativeHandleWrapper *)(intptr_t)handle_ptr;
    if (!wrapper || !wrapper->vol) return -1;
    const char *path = (*env)->GetStringUTFChars(env, path_j, NULL);
    int rc = nova_ntfs_delete_recursive(wrapper->vol, path);
    (*env)->ReleaseStringUTFChars(env, path_j, path);
    return (jint)rc;
}
