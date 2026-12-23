import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:relax_mindfulness/models/bundled_recordings.dart';
import 'package:relax_mindfulness/models/mixer_catalog.dart';
import 'package:relax_mindfulness/providers/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('all 41 sounds are unique and have real bundled cover assets', () async {
    expect(allMixerTracks, hasLength(41));
    expect(allMixerTracks.map((track) => track.name).toSet(), hasLength(41));
    final paths = allMixerTracks.map((track) => track.coverAsset).toSet();
    for (final path in paths) {
      expect(path, startsWith('assets/images/'));
      expect(
        (await rootBundle.load(path)).lengthInBytes,
        greaterThan(0),
        reason: path,
      );
    }
  });

  test('every card has a recording or stream, and no health claims', () {
    for (final track in allMixerTracks) {
      expect(
        AppState.hasAmbientSource(track.name),
        isTrue,
        reason: '${track.name} would be a silent card',
      );
      expect(
        '${track.name} ${track.description}',
        isNot(
          matches(
            RegExp(r'heal|pain|tissue|miracle|\dHz', caseSensitive: false),
          ),
        ),
      );
    }
    for (final category in mixerCategories) {
      expect(category.tracks, isNotEmpty, reason: category.label);
    }
  });

  test(
    'the replacement library has 18 distinct local sources, not aliases',
    () async {
      expect(bundledRecordings, hasLength(18));
      final bytes = <String>{};
      for (final recording in bundledRecordings) {
        expect(
          allMixerTracks.any((track) => track.name == recording.name),
          isTrue,
        );
        expect(AppState.localSoundAssets[recording.name], recording.assetPath);
        final data = await rootBundle.load(recording.assetPath);
        bytes.add(
          base64Encode(
            data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          ),
        );
      }
      expect(bytes, hasLength(18), reason: 'Aliases are not new recordings');
      expect(
        bundledRecordings.any(
          (recording) => recording.assetPath.contains('calm_guided'),
        ),
        isFalse,
      );
    },
  );

  test(
    'new sources have per-file provenance and never fall back to unrelated streams',
    () async {
      final manifest =
          jsonDecode(
                await rootBundle.loadString('assets/sounds/ambient_pack.json'),
              )
              as Map<String, dynamic>;
      final entries = (manifest['sounds'] as List).cast<Map<String, dynamic>>();
      expect(entries, hasLength(12));
      expect(
        entries.where((entry) => entry['kind'] == 'field-recording'),
        hasLength(7),
      );
      expect(
        entries.where((entry) => entry['kind'] == 'generated-noise'),
        hasLength(5),
      );
      for (final entry in entries) {
        final name = entry['name'] as String;
        final choice = bundledRecordings.singleWhere(
          (recording) => recording.name == name,
        );
        expect(choice.assetPath, entry['asset']);
        expect(choice.credit, isNotEmpty);
        expect(AppState.hasAmbientSource(name), isTrue);
        expect(AppState.soundStreamUrls.containsKey(name), isFalse);
        expect(entry['sha256'], matches(RegExp(r'^[0-9a-f]{64}$')));
      }
    },
  );

  test('legacy names explicitly share their source identity', () {
    expect(bundledSoundAssets['Cozy Hearth'], bundledSoundAssets['Campfire']);
    expect(
      bundledSoundAssets['Singing Bowls'],
      bundledSoundAssets['Temple Bowl'],
    );
    expect(
      bundledSoundAssets['Wind Chimes'],
      bundledSoundAssets['Bamboo Chimes'],
    );
  });

  test(
    'recording families contain different existing sources, never rain aliases',
    () {
      expect(bundledRecordingFamilies, {
        'Fire': ['Campfire', 'Fireplace'],
        'Birds': ['Forest Birds', 'Woodland Morning'],
      });
      for (final entry in bundledRecordingFamilies.entries) {
        final choices = recordingChoicesForName(entry.value.first);
        expect(choices.map((recording) => recording.name), entry.value);
        expect(
          choices.map((recording) => recording.assetPath).toSet(),
          hasLength(2),
        );
        for (final name in entry.value) {
          expect(recordingFamilyForName(name), entry.key);
        }
      }
      expect(recordingFamilyForName('Cozy Hearth'), 'Fire');
      expect(
        recordingChoicesForName(
          'Cozy Hearth',
        ).map((recording) => recording.name),
        ['Campfire', 'Fireplace'],
      );
      for (final name in [
        'Soft Rain',
        'Light Drizzle',
        'Rain on Umbrella',
        'not a source',
      ]) {
        expect(recordingFamilyForName(name), isNull);
        expect(recordingChoicesForName(name), isEmpty);
      }
    },
  );

  test(
    'prepared legacy loops keep originals and rights unresolved without extra choices',
    () async {
      final manifest =
          jsonDecode(
                await rootBundle.loadString(
                  'assets/sounds/placeholder_loops.json',
                ),
              )
              as Map<String, dynamic>;
      expect(manifest['additional_recordings'], 0);
      expect(manifest['rights_status'], 'legacy-provenance-unresolved');
      final edits = (manifest['loops'] as List).cast<Map<String, dynamic>>();
      expect(edits, hasLength(6));
      expect(bundledRecordings, hasLength(18));
      for (final edit in edits) {
        final name = edit['name'] as String;
        final output = edit['asset'] as String;
        final original = edit['source_asset'] as String;
        expect(output, startsWith('assets/sounds/loop_'));
        expect(output, isNot(original));
        expect(AppState.localSoundAssets[name], output);
        expect(
          bundledRecordings
              .singleWhere((recording) => recording.name == name)
              .assetPath,
          output,
        );
        expect(edit['rights_status'], 'legacy-provenance-unresolved');
        expect((await rootBundle.load(original)).lengthInBytes, greaterThan(0));
        expect((await rootBundle.load(output)).lengthInBytes, edit['bytes']);
        expect(
          edit['loop_seconds'],
          closeTo(
            (edit['input_seconds'] as num) - (edit['overlap_seconds'] as num),
            .05,
          ),
        );
      }
    },
  );
}
