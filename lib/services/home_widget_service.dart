import 'package:home_widget/home_widget.dart';

class HomeWidgetService {
  static const _appGroup = 'group.swiftreminders';
  static const small = 'SmallReminderWidget';
  static const medium = 'MediumReminderWidget';
  static const large = 'LargeReminderWidget';

  static Future<void> init() async {
    await HomeWidget.setAppGroupId(_appGroup);
  }

  static Future<void> updateNext({
    required String title,
    required String countdown,
    required int todayCount,
  }) async {
    await HomeWidget.saveWidgetData<String>('next_title', title);
    await HomeWidget.saveWidgetData<String>('next_countdown', countdown);
    await HomeWidget.saveWidgetData<String>('today_count', '$todayCount');
    await HomeWidget.updateWidget(
      androidName: small,
      qualifiedAndroidName: 'com.swiftreminders.app.$small',
    );
    await HomeWidget.updateWidget(
      androidName: medium,
      qualifiedAndroidName: 'com.swiftreminders.app.$medium',
    );
    await HomeWidget.updateWidget(
      androidName: large,
      qualifiedAndroidName: 'com.swiftreminders.app.$large',
    );
  }
}
