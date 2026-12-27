const List<String> _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String formatDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

String _time12h(DateTime d) {
  final hour = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final minute = d.minute.toString().padLeft(2, '0');
  return '$hour:$minute ${d.hour < 12 ? 'am' : 'pm'}';
}

String formatLastScan(DateTime d) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(d.year, d.month, d.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return 'today at ${_time12h(d)}';
  if (diff == 1) return 'yesterday at ${_time12h(d)}';
  return '${formatDate(d)} at ${_time12h(d)}';
}

String deriveTitle(String text) {
  for (final line in text.split('\n')) {
    final clean = line.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (clean.isEmpty) continue;
    if (clean.length <= 42) return clean;
    return '${clean.substring(0, 41).trimRight()}…';
  }
  return 'Screenshot';
}
