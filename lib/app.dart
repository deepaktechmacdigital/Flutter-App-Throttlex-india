
import 'package:flutter/material.dart';
import 'package:throttlex_india_new/services/notification_service.dart';
import 'core/theme/app_theme.dart';
import 'features/home/home_page.dart';

class ThrottleXApp extends StatelessWidget {
  const ThrottleXApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ThrottleX India',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      navigatorKey: NotificationService.navigatorKey,
      scaffoldMessengerKey: NotificationService.messengerKey,
      home: const HomePage(),
    );
  }
}
