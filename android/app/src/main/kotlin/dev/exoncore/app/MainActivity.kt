package dev.exoncore.app

import android.content.Intent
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
            if (d.isVirtual) continue
            val pad = d.supportsSource(InputDevice.SOURCE_GAMEPAD) || d.supportsSource(InputDevice.SOURCE_JOYSTICK)
            if (!pad && !d.supportsSource(InputDevice.SOURCE_DPAD)) continue
            val base = "android:" + d.descriptor
            val key = if (next.containsValue(base)) "$base:$id" else base
            next[id] = key
            list.add(mapOf("id" to key, "name" to (d.name + " · " + id), "remote" to !pad))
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

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "exoncore/archives")
            .setMethodCallHandler { call, result ->
                if (call.method != "view") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                try {
                    val root = File(filesDir, "ExonCore/downloads").canonicalFile
                    val file = File(call.arguments as String).canonicalFile
                    require(file.isFile && file.path.startsWith(root.path + File.separator))
                    val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
                    val mime = if (file.extension.equals("zip", true)) "application/zip" else "application/octet-stream"
                    val open = Intent(Intent.ACTION_VIEW).apply {
                        setDataAndType(uri, mime)
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    }
                    startActivity(Intent.createChooser(open, "Emülatör seç"))
                    result.success(true)
                } catch (error: Exception) {
                    result.error("ARCHIVE_OPEN", error.message, null)
                }
            }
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
                    try {
                        val file = File(apkPath)
                        val uri = FileProvider.getUriForFile(
                            this,
                            "${applicationContext.packageName}.fileprovider",
                            file
                        )
                        val intent = Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(uri, "application/vnd.android.package-archive")
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("INSTALL_ERROR", e.message, null)
                    }
                } else {
                    result.notImplemented()
                }
            }
    }
}
