String mainTime(DateTime time) =>
    '${time.day.toString().padLeft(2, '0')}/'
    '${time.month.toString().padLeft(2, '0')}/${time.year} '
    '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
