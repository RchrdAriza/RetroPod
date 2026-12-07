import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:retropod/core/constants/constants.dart';
import 'package:retropod/core/constants/online_audio_files_metadata.dart';
import 'package:retropod/core/models/music_metadata.dart';
import 'package:retropod/core/providers/device_directory_provider.dart';
import 'package:retropod/core/repositories/metadata_reader_repository.dart';
import 'package:retropod/core/services/cover_art_store.dart';
import 'package:retropod/features/settings/controller/settings_preferences_controller.dart';

final audioFilesServiceProvider =
    AsyncNotifierProvider<
      AudioFilesServiceNotifier,
      UnmodifiableListView<MusicMetadata>
    >(AudioFilesServiceNotifier.new);

class AudioFilesServiceNotifier
    extends AsyncNotifier<UnmodifiableListView<MusicMetadata>> {
  @override
  Future<UnmodifiableListView<MusicMetadata>> build() async {
    return getAudioFilesMetadata();
  }

  Future<UnmodifiableListView<MusicMetadata>> getAudioFilesMetadata() async {
    state = const AsyncLoading();
    try {
      if (ref.read(settingsPreferencesControllerProvider).fetchOnlineMusic) {
        return UnmodifiableListView(onlineDemoAudioFilesMetaData);
      }
      // Fetch metadata from local files
      else {
        final Box<MusicMetadata> metadataBox = Hive.box<MusicMetadata>(
          Constants.metadataBoxName,
        );
        // Check if the metadata box is empty
        if (metadataBox.isEmpty) {
          if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
            final newDirectory = await FilePicker.getDirectoryPath(
              dialogTitle: "Select Music Directory",
              lockParentWindow: true,
              initialDirectory: ref
                  .read(deviceDirectoryProvider)
                  .requireValue
                  .musicFolderPath,
            );
            if (newDirectory != null) {
              final result = await compute(
                ref
                    .read(metadataReaderRepositoryProvider)
                    .extractMetadataFromDirectory,
                newDirectory,
              );
              final List<MusicMetadata> restored = _restoreSavedCovers(result);
              await metadataBox.addAll(restored);
              return UnmodifiableListView(restored);
            } else {
              return UnmodifiableListView([]);
            }
          } else if (Platform.isIOS) {
            final pickedFiles = await FilePicker.pickFiles(
              allowMultiple: true,
              dialogTitle: "Pick Song Files",
            );

            if (pickedFiles == null || pickedFiles.files.isEmpty) {
              return UnmodifiableListView([]);
            }

            final result = await compute(
              ref
                  .read(metadataReaderRepositoryProvider)
                  .extractMetadataFromFiles,
              pickedFiles.files.map((f) => f.path!).toList(),
            );

            final List<MusicMetadata> restored = _restoreSavedCovers(result);
            await metadataBox.addAll(restored);
            return UnmodifiableListView(restored);
          }
          // On Android Automatically Fetch Music Files
          else {
            final OnAudioQuery audioQuery = OnAudioQuery();
            final queriedSongs = await audioQuery.querySongs();

            final result = await compute(
              ref
                  .read(metadataReaderRepositoryProvider)
                  .extractMetadataFromFiles,
              queriedSongs.map((e) => e.data).toList(growable: false),
            );
            final List<MusicMetadata> restored = _restoreSavedCovers(result);
            await metadataBox.addAll(restored);
            return UnmodifiableListView(restored);
          }
        }
        // Return cached metadata
        else {
          return UnmodifiableListView(metadataBox.values);
        }
      }
    } catch (e) {
      return UnmodifiableListView([]);
    }
  }

  List<MusicMetadata> _restoreSavedCovers(List<MusicMetadata> songs) {
    if (kIsWeb || !ref.read(deviceDirectoryProvider).hasValue) {
      return songs;
    }
    final String thumbnailsDir =
        '${ref.read(deviceDirectoryProvider).requireValue.documentsDirectory.path}/RetroPod/thumbnails';
    final CoverArtStore store = CoverArtStore.load(thumbnailsDir);
    return store.restoreMissingCovers(songs);
  }
}
