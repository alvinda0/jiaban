package com.example.jiaban

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.example.jiaban/bluetooth"
    private val PERMISSION_REQUEST_CODE = 1001
    private var bluetoothHandler: BluetoothHandler? = null
    private var pendingResult: MethodChannel.Result? = null
    
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        
        bluetoothHandler = BluetoothHandler(this)
        
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "isBluetoothEnabled" -> {
                    result.success(bluetoothHandler?.isBluetoothEnabled() ?: false)
                }
                "enableBluetooth" -> {
                    bluetoothHandler?.enableBluetooth(result)
                }
                "getBondedDevices" -> {
                    if (checkBluetoothPermissions()) {
                        bluetoothHandler?.getBondedDevices(result)
                    } else {
                        pendingResult = result
                        requestBluetoothPermissions()
                    }
                }
                "printTest" -> {
                    val address = call.argument<String>("address")
                    if (address != null) {
                        if (checkBluetoothPermissions()) {
                            bluetoothHandler?.printTest(address, result)
                        } else {
                            result.error("PERMISSION_DENIED", "Bluetooth permission not granted", null)
                        }
                    } else {
                        result.error("INVALID_ARGUMENT", "Address is required", null)
                    }
                }
                "printRawData" -> {
                    val address = call.argument<String>("address")
                    val data = call.argument<List<Int>>("data")
                    if (address != null && data != null) {
                        if (checkBluetoothPermissions()) {
                            val byteArray = data.map { it.toByte() }.toByteArray()
                            bluetoothHandler?.printRawData(address, byteArray, result)
                        } else {
                            result.error("PERMISSION_DENIED", "Bluetooth permission not granted", null)
                        }
                    } else {
                        result.error("INVALID_ARGUMENT", "Address and data are required", null)
                    }
                }
                else -> {
                    result.notImplemented()
                }
            }
        }
    }
    
    private fun checkBluetoothPermissions(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            ContextCompat.checkSelfPermission(this, Manifest.permission.BLUETOOTH_SCAN) == PackageManager.PERMISSION_GRANTED &&
            ContextCompat.checkSelfPermission(this, Manifest.permission.BLUETOOTH_CONNECT) == PackageManager.PERMISSION_GRANTED
        } else {
            ContextCompat.checkSelfPermission(this, Manifest.permission.BLUETOOTH) == PackageManager.PERMISSION_GRANTED &&
            ContextCompat.checkSelfPermission(this, Manifest.permission.BLUETOOTH_ADMIN) == PackageManager.PERMISSION_GRANTED
        }
    }
    
    private fun requestBluetoothPermissions() {
        val permissions = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            arrayOf(
                Manifest.permission.BLUETOOTH_SCAN,
                Manifest.permission.BLUETOOTH_CONNECT,
                Manifest.permission.ACCESS_FINE_LOCATION
            )
        } else {
            arrayOf(
                Manifest.permission.BLUETOOTH,
                Manifest.permission.BLUETOOTH_ADMIN,
                Manifest.permission.ACCESS_FINE_LOCATION
            )
        }
        
        ActivityCompat.requestPermissions(this, permissions, PERMISSION_REQUEST_CODE)
    }
    
    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        
        if (requestCode == PERMISSION_REQUEST_CODE) {
            if (grantResults.isNotEmpty() && grantResults.all { it == PackageManager.PERMISSION_GRANTED }) {
                pendingResult?.let { result ->
                    bluetoothHandler?.getBondedDevices(result)
                    pendingResult = null
                }
            } else {
                pendingResult?.error("PERMISSION_DENIED", "Bluetooth permissions not granted", null)
                pendingResult = null
            }
        }
    }
}
