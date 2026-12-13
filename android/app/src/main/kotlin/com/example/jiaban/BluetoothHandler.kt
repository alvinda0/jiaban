package com.example.jiaban

import android.Manifest
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothSocket
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.ActivityCompat
import io.flutter.plugin.common.MethodChannel
import java.io.IOException
import java.io.OutputStream
import java.util.UUID

class BluetoothHandler(private val context: Context) {
    private val bluetoothManager: BluetoothManager = context.getSystemService(Context.BLUETOOTH_SERVICE) as BluetoothManager
    private val bluetoothAdapter: BluetoothAdapter? = bluetoothManager.adapter
    private val SPP_UUID = UUID.fromString("00001101-0000-1000-8000-00805F9B34FB")
    
    fun isBluetoothEnabled(): Boolean {
        return bluetoothAdapter?.isEnabled ?: false
    }
    
    fun enableBluetooth(result: MethodChannel.Result) {
        if (bluetoothAdapter == null) {
            result.error("NO_BLUETOOTH", "Device doesn't support Bluetooth", null)
            return
        }
        
        if (!bluetoothAdapter.isEnabled) {
            result.success(false)
        } else {
            result.success(true)
        }
    }
    
    fun getBondedDevices(result: MethodChannel.Result) {
        if (bluetoothAdapter == null) {
            result.error("NO_BLUETOOTH", "Device doesn't support Bluetooth", null)
            return
        }
        
        // Check permission
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            if (ActivityCompat.checkSelfPermission(context, Manifest.permission.BLUETOOTH_CONNECT) != PackageManager.PERMISSION_GRANTED) {
                result.error("PERMISSION_DENIED", "Bluetooth permission not granted", null)
                return
            }
        }
        
        val bondedDevices: Set<BluetoothDevice>? = bluetoothAdapter.bondedDevices
        val deviceList = mutableListOf<Map<String, String>>()
        
        bondedDevices?.forEach { device ->
            deviceList.add(mapOf(
                "name" to (device.name ?: "Unknown"),
                "address" to device.address
            ))
        }
        
        result.success(deviceList)
    }
    
    fun printTest(address: String, result: MethodChannel.Result) {
        Thread {
            try {
                if (bluetoothAdapter == null) {
                    result.error("NO_BLUETOOTH", "Device doesn't support Bluetooth", null)
                    return@Thread
                }
                
                // Check permission
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    if (ActivityCompat.checkSelfPermission(context, Manifest.permission.BLUETOOTH_CONNECT) != PackageManager.PERMISSION_GRANTED) {
                        result.error("PERMISSION_DENIED", "Bluetooth permission not granted", null)
                        return@Thread
                    }
                }
                
                val device = bluetoothAdapter.getRemoteDevice(address)
                var socket: BluetoothSocket? = null
                var outputStream: OutputStream? = null
                
                try {
                    // Try secure connection first
                    try {
                        socket = device.createRfcommSocketToServiceRecord(SPP_UUID)
                        socket.connect()
                    } catch (e: IOException) {
                        android.util.Log.e("BluetoothHandler", "Secure connection failed, trying insecure...")
                        socket?.close()
                        
                        // Fallback: Try insecure connection
                        try {
                            socket = device.createInsecureRfcommSocketToServiceRecord(SPP_UUID)
                            socket.connect()
                        } catch (e2: IOException) {
                            android.util.Log.e("BluetoothHandler", "Insecure connection failed, trying reflection...")
                            socket?.close()
                            
                            // Fallback: Try reflection method (channel 1)
                            try {
                                val method = device.javaClass.getMethod("createRfcommSocket", Int::class.javaPrimitiveType)
                                socket = method.invoke(device, 1) as BluetoothSocket
                                socket.connect()
                            } catch (e3: Exception) {
                                android.util.Log.e("BluetoothHandler", "All connection methods failed")
                                throw IOException("Failed to connect to device after trying all methods: ${e3.message}")
                            }
                        }
                    }
                    
                    if (socket == null || !socket.isConnected) {
                        throw IOException("Socket is null or not connected")
                    }
                    
                    outputStream = socket.outputStream
                    
                    android.util.Log.d("BluetoothHandler", "Socket connected, preparing to send data...")
                    
                    // Method 1: Paling sederhana - Plain ASCII text dengan CR+LF
                    val text = StringBuilder()
                    text.append("\n\n") // Start dengan beberapa baris kosong
                    text.append("================================\n")
                    text.append("     TEST PRINT\n")
                    text.append("================================\n")
                    text.append("Tanggal: ")
                    text.append(java.text.SimpleDateFormat("dd/MM/yyyy HH:mm:ss").format(java.util.Date()))
                    text.append("\n")
                    text.append("Printer terhubung!\n")
                    text.append("================================\n")
                    text.append("\n\n\n\n\n\n\n\n") // Banyak baris kosong untuk dorong kertas
                    
                    // Convert to bytes and send
                    val bytes = text.toString().toByteArray(Charsets.US_ASCII)
                    android.util.Log.d("BluetoothHandler", "Sending ${bytes.size} bytes...")
                    
                    outputStream.write(bytes)
                    outputStream.flush()
                    
                    android.util.Log.d("BluetoothHandler", "Data sent, waiting...")
                    Thread.sleep(1000) // Wait longer
                    
                    // Send form feed to trigger print (some printers need this)
                    outputStream.write(0x0C) // Form feed
                    outputStream.flush()
                    Thread.sleep(200)
                    
                    // Send additional line feeds
                    for (i in 1..10) {
                        outputStream.write(0x0A) // Line feed
                    }
                    outputStream.flush()
                    Thread.sleep(200)
                    
                    android.util.Log.d("BluetoothHandler", "Print completed successfully")
                    
                    result.success(true)
                } catch (e: IOException) {
                    android.util.Log.e("BluetoothHandler", "Connection error: ${e.message}")
                    result.error("CONNECTION_ERROR", "Koneksi gagal: ${e.message}. Pastikan printer ON dan tidak terhubung ke device lain.", null)
                } finally {
                    try {
                        outputStream?.close()
                        socket?.close()
                    } catch (e: IOException) {
                        android.util.Log.e("BluetoothHandler", "Error closing: ${e.message}")
                    }
                }
            } catch (e: Exception) {
                android.util.Log.e("BluetoothHandler", "General error: ${e.message}")
                result.error("ERROR", e.message, null)
            }
        }.start()
    }
    
    fun printRawData(address: String, data: ByteArray, result: MethodChannel.Result) {
        Thread {
            try {
                if (bluetoothAdapter == null) {
                    result.error("NO_BLUETOOTH", "Device doesn't support Bluetooth", null)
                    return@Thread
                }
                
                // Check permission
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    if (ActivityCompat.checkSelfPermission(context, Manifest.permission.BLUETOOTH_CONNECT) != PackageManager.PERMISSION_GRANTED) {
                        result.error("PERMISSION_DENIED", "Bluetooth permission not granted", null)
                        return@Thread
                    }
                }
                
                val device = bluetoothAdapter.getRemoteDevice(address)
                var socket: BluetoothSocket? = null
                var outputStream: OutputStream? = null
                
                try {
                    // Try secure connection first
                    try {
                        socket = device.createRfcommSocketToServiceRecord(SPP_UUID)
                        socket.connect()
                    } catch (e: IOException) {
                        socket?.close()
                        
                        // Fallback: Try insecure connection
                        try {
                            socket = device.createInsecureRfcommSocketToServiceRecord(SPP_UUID)
                            socket.connect()
                        } catch (e2: IOException) {
                            socket?.close()
                            
                            // Fallback: Try reflection method (channel 1)
                            try {
                                val method = device.javaClass.getMethod("createRfcommSocket", Int::class.javaPrimitiveType)
                                socket = method.invoke(device, 1) as BluetoothSocket
                                socket.connect()
                            } catch (e3: Exception) {
                                throw IOException("Failed to connect: ${e3.message}")
                            }
                        }
                    }
                    
                    if (socket == null || !socket.isConnected) {
                        throw IOException("Socket is null or not connected")
                    }
                    
                    outputStream = socket.outputStream
                    
                    android.util.Log.d("BluetoothHandler", "Sending ${data.size} bytes of raw data...")
                    
                    // Send data
                    outputStream.write(data)
                    outputStream.flush()
                    
                    Thread.sleep(500)
                    
                    android.util.Log.d("BluetoothHandler", "Raw data sent successfully")
                    
                    result.success(true)
                } catch (e: IOException) {
                    android.util.Log.e("BluetoothHandler", "Connection error: ${e.message}")
                    result.error("CONNECTION_ERROR", "Koneksi gagal: ${e.message}", null)
                } finally {
                    try {
                        outputStream?.close()
                        socket?.close()
                    } catch (e: IOException) {
                        // Ignore
                    }
                }
            } catch (e: Exception) {
                android.util.Log.e("BluetoothHandler", "General error: ${e.message}")
                result.error("ERROR", e.message, null)
            }
        }.start()
    }
}
