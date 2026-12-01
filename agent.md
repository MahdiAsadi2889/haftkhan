# agent.md — Haft Khan Mobile App (`haftkhan`)

This document defines the architecture, conventions, invariants, and workflows exclusively for the **native Flutter mobile application** (**هفت‌خوان: افسانه‌های ایران / Haft Khan – The Legends of Persia**). Keep all work strictly scoped to the mobile app codebase.

---

## 1. App Overview & Constraints

- **Product:** Offline-first Persian (*Farsi*, RTL) educational puzzle & mythological adventure game inspired by Ferdowsi's *Shahnameh*, designed for children aged 7–13.
- **Core Loop:** Main Menu → Interactive 3D Adventure Map (7 Khans) → Story Card Dialog (child-friendly story + authentic *Shahnameh* note + difficulty selector) → Picture Swap Puzzle (`3×3`, `4×4`, `5×5`) → Victory & Medal Rewards.
- **Target Platform & Toolchain:**
  - Dart SDK: `>=3.4.0 <4.0.0`
  - Android Application ID / Namespace: `ir.haftkhan.legends` (`minSdk = 24`, Java/Kotlin JVM target `17`).
  - Localization: Locked to Persian (`Locale('fa')`) wrapped in `Directionality(textDirection: TextDirection.rtl)`.

---

## 2. Directory Structure

All paths below are relative to the Flutter project root (`haftkhan/`):

- `lib/main.dart` — App bootstrap (`WidgetsFlutterBinding`, optional Supabase init, SQLite `AppDatabase.openDefault()`), `HaftKhanApp` (RTL wrapper + `AppLifecycleListener` for audio pause/resume), and `HaftKhanShell` (view switching between `AppView.menu`, `AppView.map`, `AppView.puzzle` and modal dialogs).
- `lib/app/`
  - `l10n/persian_utils.dart` — `toPersianDigits`, `formatDurationPersian`, `getDifficultyGridBadgeFa`.
  - `theme/app_theme.dart` — `AppColors` & `AppTheme.buildTheme()` (Material 3 light palette: `parchment`, `sandstone`, `lapis`, `saffron`, `turquoise`).
- `lib/core/`
  - `audio/persian_wav_synth.dart` — Pure Dart procedural PCM16 WAV generator (`PersianSfxWavs`, `buildAllSfxWavs()`, `buildEpicBackgroundLoopWav()`).
  - `audio/sound_engine.dart` — `SoundEnginePort` interface & `SoundEngine` (`audioplayers` wrapper with isolate pre-warming & SFX player pooling).
  - `database/app_database.dart` — Drift/SQLite schema (`levels`, `players`, `player_level_progress`, `player_rewards`, `pending_sync_ops`), WAL mode, in-memory factory for tests.
  - `models/game_models.dart` — `Difficulty`, `LevelStatus`, `KhanBiomeType`, `KhanDefinition`, `PlayerProfile`, `PlayerLevelProgress`, `PlayerReward`, `GameSnapshot`, `PendingSyncItem`, `LevelCompletionResult`.
  - `scoring/scoring.dart` — Score/star calculation, display-name sanitization, snapshot merging (`mergeServerAndLocalSnapshots`), `createInitialSnapshot`.
  - `sync/sync_client.dart` — `SyncClient` & `HaftKhanSyncClient` (HTTP `/api/*` sync with optional Supabase RPC fallback via `--dart-define`).
  - `sync/game_notifier.dart` — Riverpod `NotifierProvider<GameNotifier, GameState>` (`gameNotifierProvider`) managing state, offline sync queue, audio settings, and progress persistence.
- `lib/features/`
  - `khans/data/khans_data.dart` — Canonical metadata, stories, *Shahnameh* notes, rewards, and `assetImagePath` for all 7 Khans (`kKhans`, `getKhanById`).
  - `menu/presentation/` — `MainMenuScreen` and `widgets/persian_ornaments.dart` (`ShamsehEmblem`, `PersianCornerFiligree`).
  - `map/presentation/` — `AdventureMapScreen` (WebView 3D map + HUD + dock) and `FallbackMap25D` (native Flutter fallback when WebGL is unavailable or in tests).
  - `puzzle/domain/puzzle_engine.dart` — Pure puzzle logic (`isPuzzleSolved`, `canSwapTiles`, `applyTileSwap`, `getSmartHintPair`, `createShuffledBoard`).
  - `puzzle/presentation/puzzle_screen.dart` — Drag-and-drop & tap-to-swap puzzle UI, timer, smart hint, preview overlay, and reference guide.
  - `modals/presentation/` — `StoryCardDialog`, `VictoryDialog`, `ProgressDialog`, `SettingsDialog`.
- `assets/`
  - `images/khan_1_lion.jpg` .. `khan_7_div_sepid.jpg` — 768×768 progressive JPEGs for the 7 Khans.
  - `map3d/index.html` & `map3d/map3d.js` — Bundled offline Three.js WebView scene loaded via `loadFlutterAsset`.
- `android/` — Gradle config, `AndroidManifest.xml`, adaptive & legacy launcher icons (`res/mipmap-*`, `res/mipmap-anydpi-v26/`, `res/values/colors.xml`).
- `test/` & `integration_test/` — Unit tests (`test/unit/`), widget tests (`test/widget/`), and integration flow tests (`integration_test/app_flow_test.dart`).

---

## 3. Core Engineering Rules & Invariants

### A. Offline-First State & SQLite (`AppDatabase` & `GameNotifier`)
- **Single Source of Truth:** Local SQLite (`haft_khan_mobile.db` via `NativeDatabase.createInBackground` in WAL mode) is authoritative during offline play. All level completions, difficulty changes, settings updates, and resets persist locally first and enqueue a `PendingSyncItem` into `pending_sync_ops`.
- **Fast Writes vs Full Snapshots:** Use `db.updatePlayerFields(player)` for lightweight metadata updates (`displayName`, `lastPlayedLevel`, `soundEnabled`, `musicEnabled`, volumes) and reserve `db.saveSnapshot(snapshot)` for level completions, difficulty changes, server merges, and resets. Debounce continuous volume slider persistence (`_volumePersistTimer`).
- **Progression Invariants:**
  - Khan 1 starts `unlocked`; Khans 2–7 start `locked` and unlock strictly sequentially upon completing Khan `N`.
  - `lastPlayedLevel` must be monotonic (replaying an earlier Khan must never regress `lastPlayedLevel`).
  - Per-difficulty best score, stars, and moves are preserved inside `difficulty_progress_json`.
  - Do not hardcode backend secrets or API keys; optional endpoints/keys use `--dart-define` (`API_BASE_URL`, `SUPABASE_URL`, `SUPABASE_ANON_KEY`).

### B. Audio System (`SoundEngine` & `PersianWavSynth`)
- **Never synthesize WAV audio on the UI isolate.** All synthesis (`PersianWavSynth.buildAllSfxWavs` and `PersianWavSynth.buildEpicBackgroundLoopWav`) must run inside `Isolate.run(...)`.
- **Startup Music:** `GameNotifier.initialize()` calls `sound.setPreferences(...)` and immediately calls `unawaited(sound.unlockAndStartMusic())` whenever `loadedSnapshot.player.musicEnabled` is `true`. Keep `_musicStartInFlight` coalescing intact so concurrent triggers do not race.
- **SFX Pool:** Keep the multi-player SFX pool (`_sfxPlayers`) so rapid difficulty changes, tile taps, and snaps never drop or stall behind a previous clip.
- **Lifecycle:** `HaftKhanApp` pauses music on app pause/hide and resumes (or starts if enabled and not yet started) on resume via `handleAppLifecyclePaused`.
- **Testability:** Always preserve `SoundEnginePort` and `SoundEngine(enablePlayers: false)` so unit and widget tests run without platform audio channels.

### C. 3D Map WebView & Fallback (`AdventureMapScreen`)
- **Bridge Protocol:**
  - **JS → Dart (`HaftKhanMapChannel`):** JSON messages with `type`: `'ready'`, `'webgl_failed'`, `'khan_selected'` (`levelId: 1..7`), `'pins_updated'` (`pins: [{id, x, y, visible}]`).
  - **Dart → JS (`window.HaftKhanMap`):** `setState({selectedLevelId, qualityMode, levelsProgress})`, `selectKhan(id)`, `setPaused(bool)`.
- **Performance Discipline:**
  - Default `_qualityMode` to `'balanced'`.
  - Wrap `WebViewWidget` in a `RepaintBoundary`.
  - Pause/resume WebGL rendering on lifecycle transitions via `AppLifecycleListener` calling `window.HaftKhanMap.setPaused(...)`.
  - Never remove `FallbackMap25D` or `forceFallbackMap`: it provides graceful WebGL failure recovery and headless widget test execution.

### D. Puzzle Mechanics & UI Performance
- **Pure Domain Logic:** Keep all shuffling, move validation, snap detection, hint calculation, and completion checking inside `lib/features/puzzle/domain/puzzle_engine.dart`.
  - Correctly placed tiles (`tiles[i] == i`) are locked and cannot be swapped.
  - `createShuffledBoard` must guarantee an unsolved starting board with `<= 25%` pre-solved tiles (falling back to a cyclic derangement).
- **Grid Directionality:** Although the app is globally RTL (`TextDirection.rtl`), the puzzle board `GridView.builder` MUST stay wrapped in `Directionality(textDirection: TextDirection.ltr, ...)` so tile coordinates map geometrically left-to-right, top-to-bottom.
- **Rebuild & Image Decode Discipline:**
  - Drive the 1-second puzzle clock via `ValueNotifier<int>` + `ValueListenableBuilder<int>`—never `setState()` the whole `PuzzleScreen` every second.
  - Isolate heavy boards/cards in `RepaintBoundary`, use `precacheImage` in `didChangeDependencies`, and always specify `cacheWidth` + `gaplessPlayback: true` on `Image.asset` widgets.

### E. Linting, Style & Assets
- Obey `analysis_options.yaml`: `strict-casts: true`, `strict-raw-types: true`, `prefer_const_constructors: true`, `prefer_const_literals_to_create_immutables: true`, `avoid_print: true`, `use_super_parameters: true`.
- Keep all UI strings in natural Persian (*Farsi*) with Persian digits (`toPersianDigits`) and no system telemetry or debug overlays in production screens.
- Keep `kKhans` in `khans_data.dart` synced with existing files in `assets/images/` (`khan_1_lion.jpg` .. `khan_7_div_sepid.jpg`) and declared asset folders in `pubspec.yaml`.

---

## 4. Testing Conventions & Commands

### Testing Rules
- Always inject `AppDatabase.inMemory()`, `SoundEngine(enablePlayers: false)`, and a fake `SyncClient` via `ProviderScope` overrides in unit/widget tests.
- Pass `forceFallbackMap: true` and `listenConnectivity: false` to `HaftKhanApp` in widget tests.
- Use `await tester.ensureVisible(...)` before tapping inside scrollable dialogs (e.g. `StoryCardDialog`) and `find.textContaining(...)` when matching `Text.rich` spans (e.g. puzzle progress counters).
- Cancel/dispose all timers in stateful widgets to avoid pending-timer failures in `testWidgets`.

### Essential Commands (Run from `haftkhan/`)
```bash
# Install dependencies
flutter pub get

# Static analysis & lint check (must pass with 0 issues)
flutter analyze

# Run all unit and widget tests
flutter test

# Clean build check & release APK (use --release when benchmarking 3D/UI smoothness)
flutter clean && flutter pub get
flutter build apk --release

# Run directly on a connected device
flutter run --release
```
