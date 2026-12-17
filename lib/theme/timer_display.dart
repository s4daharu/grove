/// Formats elapsed time as H:MM:SS, including before the first hour.
String formatLiveTimer(Duration duration) {
  final seconds = duration.isNegative ? 0 : duration.inSeconds;
  final hours = seconds ~/ 3600;
  final minutes = (seconds ~/ 60 % 60).toString().padLeft(2, '0');
  final withinMinute = (seconds % 60).toString().padLeft(2, '0');
  return '$hours:$minutes:$withinMinute';
}
