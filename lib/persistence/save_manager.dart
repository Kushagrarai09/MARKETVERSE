import 'dart:io';
import 'package:path_provider/path_provider.dart';
import '../engine/game_state.dart';

class SaveManager {
  static const fileName='marketverse_save.json';
  Future<File> _file() async {
    final dir=await getApplicationDocumentsDirectory();
    return File('${dir.path}/$fileName');
  }
  Future<void> save(GameState game) async {
    game.lastSavedAt=DateTime.now().toUtc();
    final file=await _file();
    final temp=File('${file.path}.tmp');
    await temp.writeAsString(game.save(),flush:true);
    if(await file.exists()) {
      final backup=File('${file.path}.bak');
      await file.copy(backup.path);
      await file.delete();
    }
    await temp.rename(file.path);
  }
  Future<GameState?> load() async {
    final file=await _file();
    if(!await file.exists()) return null;
    try {
      final game=GameState.load(await file.readAsString());
      final elapsed=DateTime.now().toUtc().difference(game.lastSavedAt);
      // Catch up at most 7 days in one launch to avoid long launch stalls.
      final safeElapsed=elapsed > const Duration(days:7)
          ? const Duration(days:7) : elapsed;
      final minutes=safeElapsed.inMinutes;
      for(var i=0;i<minutes;i++) { game.advanceOneMinute(); }
      game.lastSavedAt=DateTime.now().toUtc();
      return game;
    } catch (_) {
      final backup=File('${file.path}.bak');
      if(await backup.exists()) {
        return GameState.load(await backup.readAsString());
      }
      rethrow;
    }
  }
}