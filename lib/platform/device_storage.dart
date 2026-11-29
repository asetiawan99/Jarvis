import 'package:flutter/services.dart';

/// Ruang kosong dan SHA-256 file lewat kanal Android (MainActivity).
/// Hash dihitung di thread latar Android dengan MessageDigest.
class DeviceStorage {
  const DeviceStorage();

  static const _channel = MethodChannel('com.antech.jarvis/device');

  Future<int?> freeBytes(String path) async {
    try {
      return await _channel.invokeMethod<int>('freeBytes', {'path': path});
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  Future<String?> sha256(String path) async {
    try {
      return await _channel.invokeMethod<String>('sha256File', {'path': path});
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
