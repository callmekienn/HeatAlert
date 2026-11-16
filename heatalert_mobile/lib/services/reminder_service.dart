import 'package:flutter/material.dart';

class ReminderService {
  // Singleton pattern
  static final ReminderService _instance = ReminderService._internal();
  factory ReminderService() => _instance;
  ReminderService._internal();

  // ValueNotifier para alerto ang Safe Hours kapag nagbago ang interval
  final ValueNotifier<int> intervalMinutes = ValueNotifier<int>(60);

  void updateInterval(int minutes) {
    intervalMinutes.value = minutes;
  }

  /// Kinakalkula ang oras ng susunod na inom ng tubig base sa interval
  String getNextReminderTime() {
    final DateTime target = DateTime.now().add(Duration(minutes: intervalMinutes.value));
    final int hour = target.hour;
    final int minute = target.minute;
    final String period = hour >= 12 ? 'PM' : 'AM';
    final int hour12 = hour > 12 ? hour - 12 : (hour == 0 ? 12 : hour);
    final String minStr = minute.toString().padLeft(2, '0');

    return '$hour12:$minStr $period';
  }
}