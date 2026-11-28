import 'dart:convert';

import 'package:crypto/crypto.dart' show sha256;
import 'package:drift/drift.dart';

import 'database.dart';

/// Keys that must never travel in a backup file. Premium is restored from
/// the store, never trusted from a user-editable file.
const _privateKeys = {'premium', 'ads.lastInterstitial', 'ads.gamesSinceAd'};

class BackupException implements Exception {
  final String message;

  BackupException(this.message);

  @override
  String toString() => message;
}

class ImportSummary {
  final int results, saves, settings;
  const ImportSummary(this.results, this.saves, this.settings);
}

/// Turns the whole database into one JSON document and back.
class BackupService {
  static const format = 'game-studio-backup';
  static const formatVersion = 1;

  final AppDatabase db;

  /// The app's id, stamped into every file. A Sudoku backup must never be
  /// merged into the Spider app.
  final String appId;
  final String appName;
  BackupService(this.db, {required this.appId, required this.appName});

  Future<String> exportJson() async {
    final results = await db.select(db.gameResults).get();
    final saves = await db.select(db.savedGames).get();
    final kv = await db.select(db.keyValues).get();

    final data = {
      'results': [
        for (final r in results)
          {
            'uid': r.uid,
            'gameId': r.gameId,
            'variant': r.variant,
            'won': r.won,
            'durationSeconds': r.durationSeconds,
            'score': r.score,
            'mistakes': r.mistakes,
            'playedAt': r.playedAt.toUtc().toIso8601String(),
          },
      ],
      'saves': [
        for (final s in saves)
          {
            'gameId': s.gameId,
            'stateJson': s.stateJson,
            'updatedAt': s.updatedAt.toUtc().toIso8601String(),
          },
      ],
      'settings': {
        for (final k in kv)
          if (!_privateKeys.contains(k.key)) k.key: k.value,
      },
    };

    final payload = jsonEncode(data);
    return const JsonEncoder.withIndent('  ').convert({
      'format': format,
      'version': formatVersion,
      'app': appId,
      'schemaVersion': db.schemaVersion,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      // Detects truncated or hand-edited files. Not a security feature.
      'sha256': sha256.convert(utf8.encode(payload)).toString(),
      'data': data,
    });
  }

  /// Merges a backup into this device:
  ///  * results: union, de-duplicated by uid
  ///  * saved games: the newer one wins
  ///  * settings: the file wins
  Future<ImportSummary> importJson(String text) async {
    final Map doc;
    try {
      doc = jsonDecode(text) as Map;
    } on FormatException {
      throw BackupException('This is not a $appName backup file.');
    }

    if (doc['format'] != format) {
      throw BackupException('This is not a $appName backup file.');
    }
    if (doc['app'] != appId) {
      throw BackupException(
        'This backup belongs to another app (${doc['app']}).',
      );
    }
    if ((doc['version'] as int) > formatVersion) {
      throw BackupException(
        'Backup is from a newer app version. Update first.',
      );
    }

    final data = doc['data'] as Map;
    final checksum = sha256.convert(utf8.encode(jsonEncode(data))).toString();
    if (checksum != doc['sha256']) {
      throw BackupException('Backup file is damaged (checksum mismatch).');
    }

    var nResults = 0, nSaves = 0, nSettings = 0;
    await db.transaction(() async {
      final before = (await db.select(db.gameResults).get()).length;
      for (final r in (data['results'] as List).cast<Map>()) {
        await db
            .into(db.gameResults)
            .insert(
              GameResultsCompanion.insert(
                uid: r['uid'] as String,
                gameId: r['gameId'] as String,
                variant: r['variant'] as String,
                won: r['won'] as bool,
                durationSeconds: r['durationSeconds'] as int,
                score: Value(r['score'] as int),
                // Absent in files from app versions before schema 2.
                mistakes: Value(r['mistakes'] as int? ?? 0),
                playedAt: DateTime.parse(r['playedAt'] as String),
              ),
              mode: InsertMode.insertOrIgnore, // same uid = already have it
            );
      }
      nResults = (await db.select(db.gameResults).get()).length - before;

      for (final s in (data['saves'] as List).cast<Map<String, dynamic>>()) {
        final incoming = DateTime.parse(s['updatedAt'] as String);
        final existing =
            await (db.select(db.savedGames)
                  ..where((t) => t.gameId.equals(s['gameId'] as String)))
                .getSingleOrNull();
        if (existing == null || existing.updatedAt.isBefore(incoming)) {
          await db
              .into(db.savedGames)
              .insertOnConflictUpdate(
                SavedGamesCompanion.insert(
                  gameId: s['gameId'] as String,
                  stateJson: s['stateJson'] as String,
                  updatedAt: incoming,
                ),
              );
          nSaves++;
        }
      }
      final settings = (data['settings'] as Map).cast<String, String>();
      for (final e in settings.entries) {
        if (_privateKeys.contains(e.key)) continue;
        await db
            .into(db.keyValues)
            .insertOnConflictUpdate(
              KeyValuesCompanion.insert(key: e.key, value: e.value),
            );
        nSettings++;
      }
    });

    return ImportSummary(nResults, nSaves, nSettings);
  }
}
