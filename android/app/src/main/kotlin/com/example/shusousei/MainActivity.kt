package com.example.shusousei

import android.bluetooth.BluetoothAdapter
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.PermissionInfo
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)

    MethodChannel(
      flutterEngine.dartExecutor.binaryMessenger,
      "shusousei/system_settings"
    ).setMethodCallHandler { call, result ->
      when (call.method) {
        "isBluetoothEnabled" -> {
          val enabled = try {
            BluetoothAdapter.getDefaultAdapter()?.isEnabled == true
          } catch (_: Throwable) {
            false
          }
          result.success(enabled)
        }
        "openBluetoothSettings" -> {
          startActivity(Intent(Settings.ACTION_BLUETOOTH_SETTINGS))
          result.success(true)
        }
        "openLocationSettings" -> {
          startActivity(Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS))
          result.success(true)
        }
        "isPermissionConfigurable" -> {
          val permission = call.argument<String>("permission")
          if (permission == null) {
            result.success(false)
          } else {
            result.success(isPermissionConfigurable(permission))
          }
        }
        else -> result.notImplemented()
      }
    }
  }

  private fun isPermissionConfigurable(permissionName: String): Boolean {
    if (!hasRuntimePermissionApi()) {
      return false
    }

    val info = try {
      applicationContext.packageManager.getPermissionInfo(permissionName, 0)
    } catch (_: PackageManager.NameNotFoundException) {
      null
    } catch (_: Throwable) {
      null
    }

    if (info == null) {
      return false
    }

    val baseProtectionLevel = info.protectionLevel and PermissionInfo.PROTECTION_MASK_BASE
    return baseProtectionLevel == PermissionInfo.PROTECTION_DANGEROUS
  }

  private fun hasRuntimePermissionApi(): Boolean {
    return try {
      Class.forName("android.content.Context").getMethod(
        "checkSelfPermission",
        String::class.java
      )
      Class.forName("android.app.Activity").getMethod(
        "requestPermissions",
        Array<String>::class.java,
        Int::class.javaPrimitiveType
      )
      true
    } catch (_: Throwable) {
      false
    }
  }
}
