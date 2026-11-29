import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/platform/local_notifications_gateway.dart';

void main() {
  test('kanal pengingat berbunyi dengan volume dan nada alarm', () {
    const channel = LocalNotificationsGateway.channel;
    expect(channel.audioAttributesUsage, AudioAttributesUsage.alarm);
    expect(channel.playSound, isTrue);
    expect(channel.enableVibration, isTrue);
    expect(channel.importance, Importance.max);
    expect(channel.sound?.sound, 'content://settings/system/alarm_alert');
  });

  test('kanal baru memakai ID baru, kanal lama dihapus', () {
    // Pengaturan kanal Android tidak bisa diubah setelah dibuat.
    expect(
      LocalNotificationsGateway.channelId,
      isNot(LocalNotificationsGateway.legacyChannelId),
    );
    expect(LocalNotificationsGateway.legacyChannelId, 'pengingat_kegiatan');
  });
}
