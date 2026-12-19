class GameClock {
  GameClock({DateTime? start, this.minutesPerRealSecond = 1})
      : currentTime = start ?? DateTime.utc(2026, 1, 1) {
    if (minutesPerRealSecond <= 0) throw ArgumentError('Speed must be positive.');
  }
  GameClock._restore(this.currentTime, this.minutesPerRealSecond);
  DateTime currentTime;
  double minutesPerRealSecond;
  void advanceMinutes(int minutes) {
    if (minutes < 0) throw ArgumentError('Cannot reverse game time.');
    currentTime = currentTime.add(Duration(minutes: minutes));
  }
  void advanceRealDuration(Duration elapsed) {
    if (elapsed.isNegative) return;
    final minutes = (elapsed.inMilliseconds / 1000 *
        minutesPerRealSecond).floor();
    advanceMinutes(minutes);
  }
  Map<String,dynamic> toJson() => {
    'currentTime':currentTime.toIso8601String(),
    'minutesPerRealSecond':minutesPerRealSecond,
  };
  factory GameClock.fromJson(Map<String,dynamic> j) => GameClock._restore(
    DateTime.parse(j['currentTime']),
    (j['minutesPerRealSecond'] as num).toDouble(),
  );
}