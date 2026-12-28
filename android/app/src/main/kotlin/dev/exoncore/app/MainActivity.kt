package dev.exoncore.app

import android.content.Intent
import android.content.ClipData
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.hardware.input.InputManager
import android.view.InputDevice
import android.view.KeyEvent
import android.view.MotionEvent
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity(), InputManager.InputDeviceListener {
    private var pads: MethodChannel? = null
    private var capture = false
    private val ids = mutableMapOf<Int, String>()
    private val axes = mutableMapOf<Int, Set<Int>>()
    private val keys = mutableMapOf<Int, MutableSet<Int>>()
    private val manager get() = getSystemService(INPUT_SERVICE) as InputManager

    private fun refreshPads() {
        val list = mutableListOf<Map<String,Any>>()
        val next = mutableMapOf<Int,String>()
        for (id in manager.inputDeviceIds.sorted()) {
            val d = manager.getInputDevice(id) ?: continue
            val remoteName = listOf("tv", "kumanda", "remote", "televizyon", "television").any {
                d.name.contains(it, ignoreCase = true)
            }
            if (d.isVirtual && !remoteName) continue
            val pad = d.supportsSource(InputDevice.SOURCE_GAMEPAD) || d.supportsSource(InputDevice.SOURCE_JOYSTICK)
            if (!remoteName && !pad && !d.supportsSource(InputDevice.SOURCE_DPAD)) continue
            val base = "android:" + d.descriptor
            val key = if (next.containsValue(base)) "$base:$id" else base
            next[id] = key
            list.add(mapOf("id" to key, "name" to (d.name + " · " + id), "remote" to (remoteName || !pad)))
        }
        for ((id,key) in ids) if (next[id] != key) {
            keys.remove(id)
            axes.remove(id)
        }
        ids.clear()
        ids.putAll(next)
        pads?.invokeMethod("devices",list)
    }
    override fun onInputDeviceAdded(deviceId: Int) = refreshPads()
    override fun onInputDeviceChanged(deviceId: Int) = refreshPads()
    override fun onInputDeviceRemoved(deviceId: Int) = refreshPads()
    override fun onResume() {
        super.onResume()
        manager.registerInputDeviceListener(this,null)
        refreshPads()
    }
    override fun onPause() {
        manager.unregisterInputDeviceListener(this)
        pads?.invokeMethod("release",null)
        axes.clear()
        keys.clear()
        super.onPause()
    }
    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        val id = event.deviceId
        val device = ids[id]
        if (!capture || device == null) return super.dispatchKeyEvent(event)
        val b = when(event.keyCode) {
            KeyEvent.KEYCODE_BUTTON_A, KeyEvent.KEYCODE_DPAD_CENTER, KeyEvent.KEYCODE_ENTER -> 0
            KeyEvent.KEYCODE_BUTTON_X -> 1
            KeyEvent.KEYCODE_BUTTON_SELECT, KeyEvent.KEYCODE_MEDIA_REWIND -> 2
            KeyEvent.KEYCODE_BUTTON_START, KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE -> 3
            KeyEvent.KEYCODE_DPAD_UP -> 4
            KeyEvent.KEYCODE_DPAD_DOWN -> 5
            KeyEvent.KEYCODE_DPAD_LEFT -> 6
            KeyEvent.KEYCODE_DPAD_RIGHT -> 7
            KeyEvent.KEYCODE_BUTTON_B, KeyEvent.KEYCODE_MEDIA_FAST_FORWARD -> 8
            KeyEvent.KEYCODE_BUTTON_Y -> 9
            KeyEvent.KEYCODE_BUTTON_L1 -> 10
            KeyEvent.KEYCODE_BUTTON_R1 -> 11
            KeyEvent.KEYCODE_BUTTON_L2 -> 12
            KeyEvent.KEYCODE_BUTTON_R2 -> 13
            KeyEvent.KEYCODE_BUTTON_THUMBL -> 14
            KeyEvent.KEYCODE_BUTTON_THUMBR -> 15
            else -> return super.dispatchKeyEvent(event)
        }
        val pressed = keys.getOrPut(id){ mutableSetOf() }
        if(event.action == KeyEvent.ACTION_DOWN) pressed.add(b) else pressed.remove(b)
        pads?.invokeMethod("button", listOf(device,b, b in pressed || axes[id]?.contains(b)==true))
        return true
    }
    override fun onGenericMotionEvent(event: MotionEvent): Boolean {
        val id=event.deviceId
        val device=ids[id]
        if (!capture || device==null || !event.isFromSource(InputDevice.SOURCE_JOYSTICK)) return super.onGenericMotionEvent(event)
        val next=mutableSetOf<Int>()
        fun check(axis:Int,low:Int,high:Int) {
            val value=event.getAxisValue(axis)
            if(value < -0.5f) next.add(low)
            if(value > 0.5f) next.add(high)
        }
        check(MotionEvent.AXIS_HAT_X,6,7)
        check(MotionEvent.AXIS_HAT_Y,4,5)
        check(MotionEvent.AXIS_X,6,7)
        check(MotionEvent.AXIS_Y,4,5)
        if(event.getAxisValue(MotionEvent.AXIS_LTRIGGER)>0.5f)next.add(12)
        if(event.getAxisValue(MotionEvent.AXIS_RTRIGGER)>0.5f)next.add(13)
        val old=axes.put(id,next) ?: emptySet()
        for(b in old union next) if ((b in old)!=(b in next) && keys[id]?.contains(b)!=true)
            pads?.invokeMethod("button",listOf(device,b,b in next))
        return true
    }


    private val sourcesRequest = 4701
    private var pendingInstall: Pair<File, MethodChannel.Result>? = null

    private fun installerAllowed() = Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
        packageManager.canRequestPackageInstalls()

    private fun installUpdate(file: File, result: MethodChannel.Result) {
        try {
            val path = file.canonicalFile
            val directory = File(filesDir, "ExonCore/tmp_dl/updates").canonicalFile
            require(path.isFile && path.parentFile == directory && path.extension == "apk") {
                "Güncelleme dosyası bulunamadı."
            }
            val info = packageManager.getPackageArchiveInfo(path.absolutePath, 0)
            require(info?.packageName == packageName) {
                "Bu APK yüklü ExonCore sürümüne ait değil. Telefon ve TV paketlerini kontrol edin."
            }
            if (!installerAllowed()) {
                if (pendingInstall != null) {
                    result.error("BUSY", "Kurulum izni bekleniyor.", null)
                    return
                }
                pendingInstall = path to result
                try {
                    startActivityForResult(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                        Uri.parse("package:$packageName")), sourcesRequest)
                } catch (_: android.content.ActivityNotFoundException) {
                    startActivityForResult(Intent(Settings.ACTION_SECURITY_SETTINGS), sourcesRequest)
                }
                return
            }
            val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", path)
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                clipData = ClipData.newRawUri("ExonCore", uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            try {
                startActivity(intent)
            } catch (_: android.content.ActivityNotFoundException) {
                intent.action = Intent.ACTION_INSTALL_PACKAGE
                startActivity(intent)
            }
            result.success(true)
        } catch (e: Exception) {
            pendingInstall = null
            result.error("INSTALL_ERROR", e.message ?: "APK yükleyicisi açılamadı.", null)
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != sourcesRequest) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val pending = pendingInstall ?: return
        pendingInstall = null
        if (installerAllowed()) {
            installUpdate(pending.first, pending.second)
        } else {
            pending.second.error("INSTALL_PERMISSION",
                "ExonCore için bu kaynaktan uygulama yükleme izni verilmedi. İzin verdikten sonra tekrar deneyin.", null)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        pads=MethodChannel(flutterEngine.dartExecutor.binaryMessenger,"exoncore/pads")
        pads?.setMethodCallHandler { call,result ->
            when(call.method){
                "refresh" -> refreshPads()
                "capture" -> {
                    capture = call.arguments == true
                    if(!capture){ keys.clear(); axes.clear() }
                }
                else -> { result.notImplemented(); return@setMethodCallHandler }
            }
            result.success(null)
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "exoncore/updater")
            .setMethodCallHandler { call, result ->
                if (call.method == "installApk") {
                    val apkPath = call.argument<String>("apkPath")
                    if (apkPath.isNullOrBlank()) {
                        result.error("INVALID_PATH", "APK yolu bos.", null)
                        return@setMethodCallHandler
                    }
                    installUpdate(File(apkPath), result)
                } else {
                    result.notImplemented()
                }
            }
    }
}
