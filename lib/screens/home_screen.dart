import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:narcis_nadzorniki/data/disturbance_filter.dart';
import 'package:narcis_nadzorniki/data/map_layers_store.dart';
import 'package:narcis_nadzorniki/data/map_view_store.dart';
import 'package:narcis_nadzorniki/data/obmocja_store.dart';
import 'package:narcis_nadzorniki/data/zos_style_store.dart';
import 'package:narcis_nadzorniki/models/disturbance_type.dart';
import 'package:narcis_nadzorniki/models/hotspot.dart';
import 'package:narcis_nadzorniki/models/option_lists.dart';
import 'package:narcis_nadzorniki/models/walk.dart';
import 'package:narcis_nadzorniki/screens/detail_screen.dart';
import 'package:narcis_nadzorniki/screens/form_screen.dart';
import 'package:narcis_nadzorniki/screens/place_search_screen.dart';
import 'package:narcis_nadzorniki/screens/profile_screen.dart';
import 'package:narcis_nadzorniki/screens/type_selection_screen.dart';
import 'package:narcis_nadzorniki/services/location_service.dart';
import 'package:narcis_nadzorniki/services/place_search_service.dart';
import 'package:narcis_nadzorniki/services/track_polish.dart';
import 'package:narcis_nadzorniki/state/app_state.dart';
import 'package:narcis_nadzorniki/widgets/basemap.dart';
import 'package:narcis_nadzorniki/widgets/damaged_stores_dialog.dart';
import 'package:narcis_nadzorniki/widgets/hotspot_sheet.dart';
import 'package:narcis_nadzorniki/widgets/lost_photos_dialog.dart';
import 'package:narcis_nadzorniki/widgets/motnje_filter_sheet.dart';
import 'package:narcis_nadzorniki/widgets/obmocja_picker.dart';
import 'package:narcis_nadzorniki/widgets/obmocje_sheet.dart';
import 'package:narcis_nadzorniki/widgets/zos_layer.dart';
import 'package:provider/provider.dart';

enum AppMode { motnje, obhodi, mode3, mode4 }

class _ModeDef {
  const _ModeDef({
    required this.icon,
    required this.color,
    required this.label,
    required this.enabled,
    this.comingSoon,
  });

  final IconData icon;
  final Color color;
  final String label;
  final bool enabled;
  final String? comingSoon;
}

const Map<AppMode, _ModeDef> _modeDefs = {
  AppMode.motnje: _ModeDef(
    icon: Icons.report_problem,
    color: Colors.red,
    label: 'Motnje',
    enabled: true,
  ),
  AppMode.obhodi: _ModeDef(
    icon: Icons.directions_walk,
    color: Colors.green,
    label: 'Obhodi',
    enabled: true,
  ),
  AppMode.mode3: _ModeDef(
    icon: Icons.local_florist,
    color: Colors.grey,
    label: 'Način 3',
    enabled: false,
    comingSoon: 'Kmalu: najdbe vrst, vključno z ITV',
  ),
  AppMode.mode4: _ModeDef(
    icon: Icons.deck,
    color: Colors.grey,
    label: 'Način 4',
    enabled: false,
    comingSoon: 'Kmalu: status inventarja',
  ),
};

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  static const _sloveniaCenter = LatLng(46.15, 14.99);
  static const _sloveniaZoom = 8.0;

  final _mapController = MapController();
  final _locationService = LocationService();
  final _imagePicker = ImagePicker();
  final _mapViewStore = MapViewStore();
  final _mapLayersStore = MapLayersStore();
  final _obmocjaStore = ObmocjaStore();
  // The Območja overlay: the VPS tileset in the web's style (TB-47).
  final _zos = ZosOverlay();
  LatLng _center = _sloveniaCenter;
  double _initialZoom = _sloveniaZoom;
  bool _viewLoaded = false;
  LatLng? _userLocation;
  // Horizontal accuracy in metres. Drives the size of the translucent
  // halo around the user dot. Null until the first fix arrives.
  double? _userAccuracy;
  StreamSubscription<UserPosition>? _positionSub;
  // Layer choices start at MapLayers.defaults and are restored from the last
  // session in initState (TB-40).
  BasemapMode _basemapMode = MapLayers.defaults.basemap;
  bool _locating = false;

  AppMode _activeMode = AppMode.motnje;
  bool _showMotnje = MapLayers.defaults.showMotnje;
  // Motnje-layer visibility filter (author / observed-date window / status,
  // TB-6). Deliberately NOT persisted, unlike the layers (TB-40): a window
  // remembered from last week would silently hide every new record.
  MotnjeFilter _motnjeFilter = const MotnjeFilter.unfiltered();
  bool _showObhodi = MapLayers.defaults.showObhodi;
  bool _showParcele = MapLayers.defaults.showParcele;
  // Active "Območja s statusom" sublayers; Natura 2000 on by default.
  final Set<ZosKind> _activeZos = {...MapLayers.defaults.zos};
  // True while a tap's identify is in flight.
  bool _identifying = false;
  // Last Območja identify tap; drives the buffer circle on the map.
  LatLng? _obmocjaTapPoint;

  bool _plusExpanded = false;
  // Location stamped at the moment the user declared intent (tapped "+"),
  // so a downstream camera or type-selection step can't drift the GPS.
  LatLng? _capturedLocation;
  late final AppState _appState;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _zos.addListener(_onZosChanged);
    _bootstrapView();
    _restoreLayers();
    // TB-52: a photo dropped during a sync is announced once, over whatever
    // screen is open. Checked after the first frame too, for one dropped
    // before this screen existed.
    _appState = context.read<AppState>()..addListener(_tellLostPhotos);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _tellLostPhotos();
      _tellDamagedStores();
    });
  }

  /// TB-66: only start-up finds a damaged store, before this screen exists.
  void _tellDamagedStores() {
    if (!mounted) return;
    final damaged = _appState.takeDamagedStores();
    if (!damaged.isEmpty) showDamagedStoresDialog(context, damaged);
  }

  void _tellLostPhotos() {
    if (!mounted) return;
    final lost = _appState.takeLostPhotos();
    if (lost.isEmpty) return;
    // After the frame: AppState may notify while the tree is building.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) showLostPhotosDialog(context, lost);
    });
  }

  /// TB-40: the layer setup the user left the map with.
  Future<void> _restoreLayers() async {
    final saved = await _mapLayersStore.load();
    if (!mounted) return;
    if (saved != null) {
      setState(() {
        _basemapMode = saved.basemap;
        _showMotnje = saved.showMotnje;
        _showObhodi = saved.showObhodi;
        _showParcele = saved.showParcele;
        _activeZos
          ..clear()
          ..addAll(saved.zos);
      });
    }
    _syncZosTone();
  }

  /// The Območja style follows the basemap: light over OSM, dark over the
  /// satellite imagery (TB-47, as the web does).
  void _syncZosTone() {
    _zos.useTone(
        _basemapMode == BasemapMode.satellite ? ZosTone.dark : ZosTone.light);
  }

  void _onZosChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // A publish on the VPS while the app was away shows up as a new version.
    if (state == AppLifecycleState.resumed) _zos.recheck();
  }

  /// Applies a layer change and remembers it (TB-40).
  void _setLayers(VoidCallback change) {
    setState(change);
    _mapLayersStore.save(MapLayers(
      basemap: _basemapMode,
      showMotnje: _showMotnje,
      showObhodi: _showObhodi,
      showParcele: _showParcele,
      zos: {..._activeZos},
    ));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _zos
      ..removeListener(_onZosChanged)
      ..dispose();
    _appState.removeListener(_tellLostPhotos);
    _positionSub?.cancel();
    super.dispose();
  }

  Future<void> _bootstrapView() async {
    final cached = await _mapViewStore.load();
    if (!mounted) {
      return;
    }
    setState(() {
      if (cached != null) {
        _center = cached.center;
        _initialZoom = cached.zoom;
      }
      _viewLoaded = true;
    });
    // Order matters: the one-shot fix may pop the permission dialog. Only
    // start the continuous stream after that resolves so two concurrent
    // permission requests can't race.
    await _loadUserLocation();
    if (mounted) _startPositionStream();
  }

  /// Subscribes to the OS position stream so the dot + halo follow the user
  /// continuously while the app is foreground. Does NOT move the camera —
  /// that only happens on the explicit Locate button or the first cache-miss
  /// fix in `_loadUserLocation`. Saving to MapViewStore is also deliberately
  /// skipped here so we don't churn disk on every metre of movement.
  void _startPositionStream() {
    debugPrint('[gps] starting position stream');
    _positionSub = _locationService.watchPosition().listen(
      (pos) {
        debugPrint('[gps] tick lat=${pos.location.latitude.toStringAsFixed(5)} '
            'lon=${pos.location.longitude.toStringAsFixed(5)} '
            'acc=${pos.accuracy.toStringAsFixed(1)}m');
        if (!mounted) return;
        setState(() {
          _userLocation = pos.location;
          _userAccuracy = pos.accuracy;
        });
      },
      onError: (Object e, StackTrace s) {
        debugPrint('[gps] stream error: $e');
      },
      onDone: () {
        debugPrint('[gps] stream closed');
      },
    );
  }

  Future<void> _loadUserLocation() async {
    final position = await _locationService.getCurrentPosition();
    debugPrint('[gps] one-shot fix: '
        '${position == null ? "null (no permission / no service)" : "ok"}');
    if (!mounted || position == null) {
      return;
    }
    setState(() {
      _userLocation = position.location;
      _userAccuracy = position.accuracy;
      _center = position.location;
    });
    final currentZoom = _mapController.camera.zoom;
    final targetZoom = currentZoom < kUserZoom ? kUserZoom : currentZoom;
    _mapController.move(position.location, targetZoom);
    unawaited(
      _mapViewStore.save(
        MapViewport(center: position.location, zoom: targetZoom),
      ),
    );
  }

  Future<void> _recenterOnUser() async {
    setState(() => _locating = true);
    final position = await _locationService.getCurrentPosition();
    if (!mounted) {
      return;
    }
    setState(() {
      _locating = false;
      if (position != null) {
        _userLocation = position.location;
        _userAccuracy = position.accuracy;
        _center = position.location;
      }
    });
    if (position == null) {
      _showSnack('GPS lokacije ni mogoče pridobiti.');
      return;
    }
    final zoom = _mapController.camera.zoom;
    _mapController.move(position.location, zoom);
    unawaited(
      _mapViewStore.save(MapViewport(center: position.location, zoom: zoom)),
    );
  }

  Future<void> _openForm(
    AppState state, {
    LatLng? location,
    String? initialPhotoPath,
    List<SelectedDisturbanceType>? initialTypes,
    Hotspot? hotspot,
  }) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => FormScreen(
          initialLocation: location ?? _userLocation,
          initialObservers: state.lastObservers,
          mapCenter: _center,
          initialBasemap: _basemapMode,
          initialPhotoPath: initialPhotoPath,
          initialTypes: initialTypes,
          initialHotspot: hotspot,
        ),
      ),
    );
    // TB-8: a record captured during a pause still links to the walk, but the
    // walk's line is not being recorded. Say so once the record is safe, with
    // a one-tap resume. Ignored, the pause stands.
    if (saved != true || !mounted || !state.isWalkPaused) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Zapis je shranjen. Obhod je v premoru.'),
        duration: const Duration(seconds: 8),
        action: SnackBarAction(
          label: 'Nadaljuj',
          onPressed: () async {
            await state.resumeWalk();
            if (!mounted) return;
            _showSnack('Snemanje obhoda se nadaljuje.');
          },
        ),
      ),
    );
  }

  Future<void> _openSearch() async {
    final result = await Navigator.of(context).push<PlaceResult>(
      MaterialPageRoute(builder: (_) => const PlaceSearchScreen()),
    );
    if (result == null || !mounted) return;
    setState(() => _center = result.location);
    _mapController.move(result.location, 14);
  }

  void _onModeTap(AppMode mode) {
    final def = _modeDefs[mode]!;
    if (!def.enabled) {
      _showSnack(def.comingSoon ?? '${def.label}: kmalu.');
      return;
    }
    if (_activeMode != mode) {
      setState(() => _activeMode = mode);
    }
  }

  void _onPlusTap(AppState state) {
    final def = _modeDefs[_activeMode]!;
    if (!def.enabled) {
      _showSnack(def.comingSoon ?? '${def.label}: kmalu.');
      return;
    }
    if (_activeMode == AppMode.obhodi) {
      // Walk mode: single-tap toggle. Start a walk if none is running,
      // otherwise open the end-walk sheet. No speed dial — disturbances
      // are still captured via the Motnje mode (their obhodId is stamped
      // automatically by AppState when a walk is active).
      if (state.hasActiveWalk) {
        _openEndWalkSheet(state);
      } else {
        unawaited(_handleStartWalk(state));
      }
      return;
    }
    if (_activeMode != AppMode.motnje) {
      _showSnack(def.comingSoon ?? '${def.label}: kmalu.');
      return;
    }
    if (_plusExpanded) {
      _collapseSpeedDial();
      return;
    }
    setState(() {
      _plusExpanded = true;
      _capturedLocation = _userLocation;
    });
    // Kick off a fresh GPS read so it's ready by the time the user picks a
    // sub-action; falls back to the last known _userLocation otherwise.
    unawaited(_refreshCapturedLocation());
  }

  Future<void> _handleStartWalk(AppState state) async {
    if (!state.canSync && !state.isOnline) {
      // Walks created offline still queue locally (pendingSync=true) and
      // will push on the next online sync — same model as disturbances.
      // No early-return; let it through.
    }
    await state.startWalk();
    if (!mounted) return;
    _showSnack('Obhod se snema.');
  }

  Future<void> _openEndWalkSheet(AppState state) async {
    final result = await showModalBottomSheet<EndWalkResult>(
      context: context,
      isScrollControlled: true,
      builder: (_) => EndWalkSheet(pointCount: state.activePoints.length),
    );
    if (result == null || !mounted) return;
    if (result.discard) {
      await state.cancelWalk();
      if (!mounted) return;
      _showSnack('Obhod zavržen.');
      return;
    }
    final walk = await state.endWalk(
      name: result.name,
      notes: result.notes,
      transportModes: result.transportModes,
    );
    if (!mounted) return;
    if (walk == null) {
      _showSnack('Obhod brez točk — zavržen.');
    } else {
      _showSnack('Obhod shranjen (${walk.points.length} točk).');
    }
  }

  /// TB-8: one tap either way; the stop button still ends the walk.
  Future<void> _toggleWalkPause(AppState state) async {
    if (state.isWalkPaused) {
      await state.resumeWalk();
      if (!mounted) return;
      _showSnack('Snemanje obhoda se nadaljuje.');
    } else {
      await state.pauseWalk();
      if (!mounted) return;
      _showSnack('Obhod je v premoru. Pot se ne beleži.');
    }
  }

  void _collapseSpeedDial() {
    if (!_plusExpanded) return;
    setState(() {
      _plusExpanded = false;
      _capturedLocation = null;
    });
  }

  Future<void> _refreshCapturedLocation() async {
    final fresh = await _locationService.getCurrentLocation();
    if (!mounted || !_plusExpanded || fresh == null) return;
    setState(() => _capturedLocation = fresh);
  }

  /// TB-39: a tap on a hot spot. Its sheet lists its records; a new record
  /// started there is filed on it, at the hot spot's point (TB-64), through the
  /// same two flows as "+".
  Future<void> _openHotspot(AppState state, Hotspot hotspot) async {
    final entry = await showHotspotSheet(context, hotspot);
    if (!mounted || entry == null) return;
    switch (entry) {
      case HotspotEntry.photo:
        await _startPhotoFlow(state, hotspot: hotspot);
      case HotspotEntry.codebook:
        await _startCodebookFlow(state, hotspot: hotspot);
    }
  }

  Future<void> _startPhotoFlow(AppState state, {Hotspot? hotspot}) async {
    final location = _capturedLocation ?? _userLocation;
    setState(() {
      _plusExpanded = false;
      _capturedLocation = null;
    });
    XFile? picked;
    try {
      picked = await _imagePicker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1600,
        imageQuality: 85,
      );
    } on PlatformException catch (e) {
      if (!mounted) return;
      if (e.code == 'camera_access_denied') {
        _showSnack('Kamera ni dovoljena.');
      } else {
        _showSnack('Napaka pri odpiranju kamere.');
      }
      return;
    }
    if (picked == null || !mounted) return;
    await _openForm(
      state,
      location: location,
      initialPhotoPath: picked.path,
      hotspot: hotspot,
    );
  }

  Future<void> _startCodebookFlow(AppState state, {Hotspot? hotspot}) async {
    final location = _capturedLocation ?? _userLocation;
    setState(() {
      _plusExpanded = false;
      _capturedLocation = null;
    });
    final selections =
        await Navigator.of(context).push<List<SelectedDisturbanceType>>(
      MaterialPageRoute(
        builder: (_) => const TypeSelectionScreen(initialSelections: []),
      ),
    );
    if (!mounted) return;
    if (selections == null || selections.isEmpty) return;
    await _openForm(
      state,
      location: location,
      initialTypes: selections,
      hotspot: hotspot,
    );
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_viewLoaded) {
      // Suppress the first frame until the cached viewport is restored,
      // otherwise cached-location opens flash the Slovenia bounding view.
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    return Consumer<AppState>(
      builder: (context, state, _) {
        return Scaffold(
          extendBodyBehindAppBar: true,
          body: Stack(
            children: [
              Positioned.fill(
                child: FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: _center,
                    initialZoom: _initialZoom,
                    maxZoom: kMapMaxZoom,
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                    ),
                    onTap: (tapPosition, point) {
                      _center = point;
                      if (_activeZos.isNotEmpty) _identifyObmocja(point);
                    },
                    onPositionChanged: (position, _) {
                      _center = position.center;
                    },
                  ),
                  children: [
                    ...basemapTileLayers(_basemapMode),
                    if (_showParcele) ...parceleOverlayTileLayers(),
                    ?_zos.layer(_activeZos),
                    if (_activeZos.isNotEmpty && _obmocjaTapPoint != null)
                      obmocjaBufferCircleLayer(
                        _obmocjaTapPoint!,
                        ObmocjaStore.bufferRadiusMeters,
                      ),
                    if (_userLocation != null && _userAccuracy != null)
                      userAccuracyCircleLayer(
                        _userLocation!,
                        _userAccuracy!,
                      ),
                    PolylineLayer(polylines: _buildPolylines(state)),
                    MarkerLayer(markers: _buildMarkers(state)),
                  ],
                ),
              ),
              _TopChrome(
                state: state,
                basemapMode: _basemapMode,
                showMotnje: _showMotnje,
                showObhodi: _showObhodi,
                showParcele: _showParcele,
                showObmocja: _activeZos.isNotEmpty,
                onAvatarTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ProfileScreen()),
                  );
                },
                onSearchTap: _openSearch,
                onSyncTap: state.isSyncing ? null : state.syncAll,
                onBasemapChanged: (m) {
                  _setLayers(() => _basemapMode = m);
                  _syncZosTone();
                },
                onMotnjeTap: () => showMotnjeFilterSheet(
                  context,
                  showMotnje: _showMotnje,
                  onShowChanged: (v) => _setLayers(() => _showMotnje = v),
                  filter: _motnjeFilter,
                  records: state.records,
                  currentUserEmail: state.currentUser,
                  onChanged: (f) => setState(() => _motnjeFilter = f),
                ),
                onObhodiToggle: () =>
                    _setLayers(() => _showObhodi = !_showObhodi),
                onParceleToggle: () =>
                    _setLayers(() => _showParcele = !_showParcele),
                onObmocjaToggle: () => showObmocjaPicker(
                  context,
                  active: _activeZos,
                  onChanged: (zos) => _setLayers(() {
                    _activeZos
                      ..clear()
                      ..addAll(zos);
                  }),
                ),
              ),
              if (_identifying)
                Positioned(
                  top: MediaQuery.of(context).padding.top + 96,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Material(
                      elevation: 2,
                      shape: const StadiumBorder(),
                      color: Theme.of(context).colorScheme.surface,
                      child: const Padding(
                        padding:
                            EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 14,
                              height: 14,
                              child:
                                  CircularProgressIndicator(strokeWidth: 2),
                            ),
                            SizedBox(width: 8),
                            Text('Poizvedujem …', style: TextStyle(fontSize: 13)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              if (_plusExpanded)
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _collapseSpeedDial,
                  ),
                ),
              _BottomBar(
                activeMode: _activeMode,
                locating: _locating,
                onLocateTap: _locating ? null : _recenterOnUser,
                onModeTap: _onModeTap,
                onPlusTap: () => _onPlusTap(state),
                plusExpanded: _plusExpanded,
                walkActive: state.hasActiveWalk,
              ),
              if (_plusExpanded)
                _SpeedDialMiniFabs(
                  color: _modeDefs[_activeMode]!.color,
                  onPhotoTap: () => _startPhotoFlow(state),
                  onCodebookTap: () => _startCodebookFlow(state),
                ),
              if (_activeMode == AppMode.obhodi && state.hasActiveWalk)
                _WalkPauseButton(
                  color: _modeDefs[AppMode.obhodi]!.color,
                  paused: state.isWalkPaused,
                  onTap: () => _toggleWalkPause(state),
                ),
            ],
          ),
        );
      },
    );
  }

  List<Polyline> _buildPolylines(AppState state) {
    final out = <Polyline>[];
    // Historical walks under the Obhodi layer toggle. Sync prefetches
    // points for every walk in the org (own + teammate), mirroring the
    // disturbance pull, so all walks render here.
    if (_showObhodi) {
      final walks = state.walks.where((w) => w.points.isNotEmpty);
      // Teammates' walks first (drawn underneath, faint blueGrey), then the
      // user's own on top in a distinct orange, so they can pick out their own
      // tracks from the org's where paths overlap.
      for (final walk in walks.where((w) => !state.isWalkAuthoredByCurrentUser(w))) {
        // polishTrackSegments drops low-accuracy fixes, splits at large gaps so
        // driven stretches / dropouts aren't bridged, and smooths each segment
        // (TB-3, TB-22). A segment can fall below 2 points, so guard per segment.
        for (final segment in polishTrackSegments(walk.points)) {
          if (segment.length < 2) continue;
          out.add(
            Polyline(
              points: segment,
              color: Colors.blueGrey.withValues(alpha: 0.55),
              strokeWidth: 3,
            ),
          );
        }
      }
      for (final walk in walks.where((w) => state.isWalkAuthoredByCurrentUser(w))) {
        for (final segment in polishTrackSegments(walk.points)) {
          if (segment.length < 2) continue;
          out.add(
            Polyline(
              points: segment,
              color: Colors.orange.withValues(alpha: 0.8),
              strokeWidth: 4,
            ),
          );
        }
      }
    }
    // Active walk (always rendered, regardless of Obhodi toggle, so the
    // user sees their path drawing while it records). Grey while paused
    // (TB-8), so a glance tells the warden it is not recording.
    if (state.hasActiveWalk) {
      final color = state.isWalkPaused ? Colors.grey : Colors.green;
      for (final segment in polishTrackSegments(state.activePoints)) {
        if (segment.length < 2) continue;
        out.add(
          Polyline(
            points: segment,
            color: color.withValues(alpha: 0.85),
            strokeWidth: 5,
          ),
        );
      }
    }
    return out;
  }

  /// Tap-to-identify: the protected areas under the tapped point, read from
  /// the tileset itself (TB-47). Opens the list/detail sheet when one or more
  /// areas are hit; a tap on no area does nothing. A small indicator marks the
  /// in-flight query.
  Future<void> _identifyObmocja(LatLng point) async {
    if (_identifying) return;
    setState(() {
      _identifying = true;
      _obmocjaTapPoint = point;
    });
    try {
      final features = await _obmocjaStore.identify(
        point,
        _activeZos,
        readTile: _zos.readTile,
        legend: _zos.bundle?.legend ?? const {},
      );
      if (!mounted) return;
      if (features.isNotEmpty) showObmocjaSheet(context, features);
    } on ObmocjaException {
      if (mounted) _showSnack('Območja: poizvedba ni uspela.');
    } finally {
      if (mounted) setState(() => _identifying = false);
    }
  }

  List<Marker> _buildMarkers(AppState state) {
    final markers = <Marker>[];
    if (_showMotnje) {
      // Sort by observedAt ascending so the youngest records end up last in
      // the list and render on top — flutter_map draws markers in list order.
      // Deliberately unchanged by TB-27: a stacking rule worth keeping whatever
      // the fill encodes, and leaving it alone means the recolour cannot shift
      // the draw order.
      // Color encodes status obravnave (TB-27, sharing the web's palette — the
      // filter sheet's Status swatches are its legend); shape encodes
      // authorship (own = filled disc, teammate = ring). White halo keeps
      // both legible against any basemap.
      final sorted = [...state.records]
        ..sort((a, b) => a.observedAt.compareTo(b.observedAt));
      for (final record in sorted) {
        if (!_motnjeFilter.matches(record,
            currentUserEmail: state.currentUser)) {
          continue;
        }
        markers.add(
          Marker(
            point: LatLng(record.latitude, record.longitude),
            width: kRecordMarkerTapDiameter,
            height: kRecordMarkerTapDiameter,
            child: GestureDetector(
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => DetailScreen(record: record),
                  ),
                );
              },
              child: RecordMarker(
                color: recordMarkerColorForStatus(record.caseStatus),
                isMine: state.isAuthoredByCurrentUser(record),
              ),
            ),
          ),
        );
      }
    }
    if (_userLocation != null) {
      markers.add(userLocationMarker(_userLocation!));
    }
    // TB-39: hot spots ride with the Motnje layer and ignore the Motnje
    // filter, which is about records. Drawn last, above the records (a
    // visited one is ringed by its own records' dots) and above the blue dot:
    // the warden usually stands at the hot spot, and the dot would take the
    // tap.
    if (_showMotnje) {
      for (final hotspot in state.hotspots) {
        markers.add(
          Marker(
            point: LatLng(hotspot.latitude, hotspot.longitude),
            width: kRecordMarkerTapDiameter,
            height: kRecordMarkerTapDiameter,
            child: GestureDetector(
              onTap: () => _openHotspot(state, hotspot),
              child: const HotspotMarker(),
            ),
          ),
        );
      }
    }
    return markers;
  }
}

class _TopChrome extends StatelessWidget {
  const _TopChrome({
    required this.state,
    required this.basemapMode,
    required this.showMotnje,
    required this.showObhodi,
    required this.showParcele,
    required this.showObmocja,
    required this.onAvatarTap,
    required this.onSearchTap,
    required this.onSyncTap,
    required this.onBasemapChanged,
    required this.onMotnjeTap,
    required this.onObhodiToggle,
    required this.onParceleToggle,
    required this.onObmocjaToggle,
  });

  final AppState state;
  final BasemapMode basemapMode;
  final bool showMotnje;
  final bool showObhodi;
  final bool showParcele;
  final bool showObmocja;
  final VoidCallback onAvatarTap;
  final VoidCallback onSearchTap;
  final VoidCallback? onSyncTap;
  final ValueChanged<BasemapMode> onBasemapChanged;
  final VoidCallback onMotnjeTap;
  final VoidCallback onObhodiToggle;
  final VoidCallback onParceleToggle;
  final VoidCallback onObmocjaToggle;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                children: [
                  _AvatarButton(
                    email: state.currentUser ?? '',
                    onTap: onAvatarTap,
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: _SearchPill(onTap: onSearchTap)),
                  const SizedBox(width: 8),
                  _SyncStatusButton(state: state, onTap: onSyncTap),
                  const SizedBox(width: 8),
                  _ChromeIconButton(
                    icon: basemapMode == BasemapMode.satellite
                        ? Icons.map_rounded
                        : Icons.satellite_alt_rounded,
                    tooltip: basemapMode == BasemapMode.satellite
                        ? 'Zemljevid'
                        : 'Satelitska slika',
                    enabled: state.isOnline,
                    onTap: () => onBasemapChanged(
                      basemapMode == BasemapMode.satellite
                          ? BasemapMode.osm
                          : BasemapMode.satellite,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 32,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  _LayerChip(
                    icon: Icons.report_problem,
                    label: 'Motnje',
                    selected: showMotnje,
                    enabled: true,
                    onTap: onMotnjeTap,
                  ),
                  _LayerChip(
                    icon: Icons.directions_walk,
                    label: 'Obhodi',
                    selected: showObhodi,
                    enabled: true,
                    onTap: onObhodiToggle,
                  ),
                  _LayerChip(
                    icon: Icons.shield_moon_outlined,
                    label: 'Območja',
                    selected: showObmocja,
                    enabled: true,
                    onTap: onObmocjaToggle,
                  ),
                  _LayerChip(
                    icon: Icons.grid_on,
                    label: 'Parcele',
                    selected: showParcele,
                    enabled: true,
                    onTap: onParceleToggle,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AvatarButton extends StatelessWidget {
  const _AvatarButton({required this.email, required this.onTap});

  final String email;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final initial = email.isNotEmpty ? email[0].toUpperCase() : '?';
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.primary,
      shape: const CircleBorder(),
      elevation: 2,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Center(
            child: Text(
              initial,
              style: TextStyle(
                color: scheme.onPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchPill extends StatelessWidget {
  const _SearchPill({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.95),
      shape: const StadiumBorder(),
      elevation: 2,
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: const SizedBox(
          height: 40,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                Icon(Icons.search, size: 20),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Išči kraj…',
                    style: TextStyle(color: Colors.black54),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SyncStatusButton extends StatelessWidget {
  const _SyncStatusButton({required this.state, required this.onTap});

  final AppState state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isOnline = state.isOnline;
    final outOfSync = state.isOutOfSync;
    final badgeCount = state.pendingCount;

    final Color bg;
    final Color fg;
    final IconData iconData;
    final String tooltip;

    if (!isOnline) {
      bg = Colors.grey.shade300;
      fg = Colors.grey.shade800;
      iconData = Icons.cloud_off;
      tooltip = 'Brez povezave';
    } else if (outOfSync) {
      // Pull-only divergence (server has records we don't) gets a download
      // glyph; anything that needs to be sent up gets the warning glyph.
      // Either way the badge count tells the user how many records are
      // affected.
      bg = Colors.orange.shade100;
      fg = Colors.orange.shade900;
      if (state.pendingPushCount > 0) {
        iconData = Icons.cloud_upload;
        tooltip = 'Sinhroniziraj ($badgeCount neusklajenih)';
      } else {
        iconData = Icons.cloud_download;
        tooltip = 'Prenesi z strežnika ($badgeCount manjkajočih)';
      }
    } else {
      bg = Colors.green.shade100;
      fg = Colors.green.shade900;
      iconData = Icons.cloud_done;
      tooltip = 'Vse sinhronizirano';
    }

    Widget glyph;
    if (state.isSyncing) {
      glyph = SizedBox(
        width: 18,
        height: 18,
        child: CircularProgressIndicator(strokeWidth: 2, color: fg),
      );
    } else {
      glyph = Icon(iconData, color: fg, size: 22);
    }

    return Tooltip(
      message: tooltip,
      child: Material(
        color: bg,
        shape: const CircleBorder(),
        elevation: 2,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Center(child: glyph),
                if (badgeCount > 0)
                  Positioned(
                    top: -2,
                    right: -2,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.redAccent,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                      constraints: const BoxConstraints(minWidth: 18),
                      child: Text(
                        badgeCount.toString(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChromeIconButton extends StatelessWidget {
  const _ChromeIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.enabled = true,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surface;
    return Material(
      color: surface.withValues(alpha: enabled ? 0.95 : 0.6),
      shape: const CircleBorder(),
      elevation: enabled ? 2 : 0,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: enabled ? onTap : null,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Tooltip(
            message: tooltip,
            child: Icon(
              icon,
              size: 22,
              color: enabled ? null : Colors.black38,
            ),
          ),
        ),
      ),
    );
  }
}

class _LayerChip extends StatelessWidget {
  const _LayerChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = !enabled
        ? scheme.surface.withValues(alpha: 0.7)
        : selected
            ? scheme.primary
            : scheme.surface.withValues(alpha: 0.95);
    final fg = !enabled
        ? Colors.black38
        : selected
            ? scheme.onPrimary
            : Colors.black87;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Material(
        color: bg,
        shape: const StadiumBorder(),
        elevation: 1.5,
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: SizedBox(
            height: 24,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 14, color: fg),
                  const SizedBox(width: 4),
                  Text(
                    label,
                    style: TextStyle(
                      color: fg,
                      fontWeight: FontWeight.w500,
                      fontSize: 12,
                      height: 1.0,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.activeMode,
    required this.locating,
    required this.onLocateTap,
    required this.onModeTap,
    required this.onPlusTap,
    required this.plusExpanded,
    required this.walkActive,
  });

  final AppMode activeMode;
  final bool locating;
  final VoidCallback? onLocateTap;
  final ValueChanged<AppMode> onModeTap;
  final VoidCallback onPlusTap;
  final bool plusExpanded;
  final bool walkActive;

  @override
  Widget build(BuildContext context) {
    final activeColor = _modeDefs[activeMode]!.color;
    // FAB icon depends on active mode + walk state. Motnje keeps the "+"
    // (rotated 45° to look like a close glyph when the speed dial is open).
    // Obhodi shows a record-dot when idle and a stop icon while a walk
    // is recording, so the affordance is unambiguous from across the room.
    final IconData fabIcon;
    final bool rotateOnExpand;
    if (activeMode == AppMode.obhodi) {
      fabIcon = walkActive ? Icons.stop : Icons.fiber_manual_record;
      rotateOnExpand = false;
    } else {
      fabIcon = Icons.add;
      rotateOnExpand = true;
    }
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              LocateButton(locating: locating, onTap: onLocateTap),
              _ModePill(activeMode: activeMode, onTap: onModeTap),
              _PlusButton(
                color: activeColor,
                icon: fabIcon,
                rotated: rotateOnExpand && plusExpanded,
                onTap: onPlusTap,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModePill extends StatelessWidget {
  const _ModePill({required this.activeMode, required this.onTap});

  final AppMode activeMode;
  final ValueChanged<AppMode> onTap;

  // Per-slot geometry — kept in one place so the thumb position math
  // (slot * index + centering offset) stays self-consistent.
  static const double _slot = 44;
  static const double _thumb = 40;
  static const Duration _slide = Duration(milliseconds: 240);
  static const Curve _slideCurve = Curves.easeOutCubic;

  @override
  Widget build(BuildContext context) {
    final modes = AppMode.values;
    final activeIndex = modes.indexOf(activeMode);
    final activeColor = _modeDefs[activeMode]!.color;
    final scheme = Theme.of(context).colorScheme;
    // Slightly darker than surface so the raised thumb reads as elevated
    // against a recessed groove.
    final pillColor =
        Color.lerp(scheme.surface, Colors.black, 0.06) ?? scheme.surface;

    return Material(
      color: pillColor,
      shape: const StadiumBorder(),
      elevation: 2,
      shadowColor: Colors.black54,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: SizedBox(
          width: modes.length * _slot,
          height: _thumb,
          child: Stack(
            children: [
              AnimatedPositioned(
                duration: _slide,
                curve: _slideCurve,
                left: activeIndex * _slot + (_slot - _thumb) / 2,
                top: 0,
                width: _thumb,
                height: _thumb,
                child: AnimatedContainer(
                  duration: _slide,
                  curve: _slideCurve,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color.lerp(activeColor, Colors.white, 0.28) ??
                            activeColor,
                        activeColor,
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: activeColor.withValues(alpha: 0.45),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                      const BoxShadow(
                        color: Colors.black38,
                        blurRadius: 4,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: modes.map((mode) {
                  final def = _modeDefs[mode]!;
                  final isActive = mode == activeMode;
                  final Color iconColor;
                  if (!def.enabled) {
                    iconColor = Colors.black26;
                  } else if (isActive) {
                    iconColor = Colors.white;
                  } else {
                    iconColor = Colors.black87;
                  }
                  return SizedBox(
                    width: _slot,
                    height: _thumb,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => onTap(mode),
                      child: Center(
                        child: Tooltip(
                          message: def.label,
                          child: Icon(def.icon, color: iconColor, size: 22),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SpeedDialMiniFabs extends StatelessWidget {
  const _SpeedDialMiniFabs({
    required this.color,
    required this.onPhotoTap,
    required this.onCodebookTap,
  });

  final Color color;
  final VoidCallback onPhotoTap;
  final VoidCallback onCodebookTap;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      right: 16,
      bottom: 0,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 8),
        // Bar inner vertical pad (12) + plus button (64) + lift (6) + gap (12).
        child: Padding(
          padding: const EdgeInsets.only(bottom: 94),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _MiniSpeedDialButton(
                label: 'Foto',
                icon: Icons.photo_camera,
                color: color,
                onTap: onPhotoTap,
              ),
              const SizedBox(height: 12),
              _MiniSpeedDialButton(
                label: 'Šifrant',
                icon: Icons.list_alt,
                color: color,
                onTap: onCodebookTap,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// TB-8: pause or resume the walk, above the stop button in Obhodi mode. Sits
/// where the speed dial's mini buttons do, which never show in this mode.
class _WalkPauseButton extends StatelessWidget {
  const _WalkPauseButton({
    required this.color,
    required this.paused,
    required this.onTap,
  });

  final Color color;
  final bool paused;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      right: 16,
      bottom: 0,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 8),
        // Same lift as _SpeedDialMiniFabs.
        child: Padding(
          padding: const EdgeInsets.only(bottom: 94),
          child: _MiniSpeedDialButton(
            label: paused ? 'Nadaljuj' : 'Premor',
            icon: paused ? Icons.play_arrow : Icons.pause,
            color: color,
            onTap: onTap,
          ),
        ),
      ),
    );
  }
}

class _PlusButton extends StatelessWidget {
  const _PlusButton({
    required this.color,
    required this.icon,
    required this.rotated,
    required this.onTap,
  });

  final Color color;
  final IconData icon;
  final bool rotated;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Transform.translate(
      // Lift the FAB above the pill's vertical centerline so it reads as
      // hovering over the bottom row rather than sitting flush with it.
      offset: const Offset(0, -6),
      child: _RaisedCircleButton(
        color: color,
        size: 64,
        onTap: onTap,
        child: AnimatedRotation(
          turns: rotated ? 0.125 : 0,
          duration: const Duration(milliseconds: 150),
          child: Icon(icon, color: Colors.white, size: 30),
        ),
      ),
    );
  }
}

class _RaisedCircleButton extends StatelessWidget {
  const _RaisedCircleButton({
    required this.color,
    required this.size,
    required this.onTap,
    required this.child,
  });

  final Color color;
  final double size;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          // Wide diffuse colored glow — atmospheric, not edge-defining.
          BoxShadow(
            color: color.withValues(alpha: 0.22),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
          // Tight neutral contact shadow — defines the edge.
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        elevation: 0,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color.lerp(color, Colors.white, 0.3) ?? color,
                color,
              ],
            ),
          ),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: size,
              height: size,
              child: Center(child: child),
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniSpeedDialButton extends StatelessWidget {
  const _MiniSpeedDialButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: Theme.of(context).colorScheme.surface,
          shape: const StadiumBorder(),
          elevation: 4,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
        ),
        const SizedBox(width: 8),
        _RaisedCircleButton(
          color: color,
          size: 48,
          onTap: onTap,
          child: Icon(icon, color: Colors.white, size: 24),
        ),
      ],
    );
  }
}

/// What the *Končaj obhod* sheet hands back. Public, with [EndWalkSheet], only
/// so a test can open the sheet on its own (TB-43); nothing else uses them.
class EndWalkResult {
  const EndWalkResult({
    required this.discard,
    this.name,
    this.notes,
    this.transportModes = const [],
  });

  final bool discard;
  final String? name;
  final String? notes;
  final List<String> transportModes;
}

class EndWalkSheet extends StatefulWidget {
  const EndWalkSheet({super.key, required this.pointCount});

  final int pointCount;

  @override
  State<EndWalkSheet> createState() => _EndWalkSheetState();
}

class _EndWalkSheetState extends State<EndWalkSheet> {
  final _nameController = TextEditingController();
  final _notesController = TextEditingController();
  // TB-43: required, nothing preselected (owner, 2026-11-23). A remembered
  // default would be silently wrong whenever the warden changed transport.
  List<String> _modes = const [];

  @override
  void dispose() {
    _nameController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.viewInsetsOf(context).bottom;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.only(bottom: viewInsets),
      child: SafeArea(
        top: false,
        // Scrolls once the keyboard is up on a short phone: the chips made the
        // sheet taller than name + notes alone.
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Končaj obhod',
                style: textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                '${widget.pointCount} zajetih točk.',
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              Text('Sredstvo obhoda', style: textTheme.titleSmall),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final m in kWalkTransportModes)
                    FilterChip(
                      label: Text(m),
                      selected: _modes.contains(m),
                      onSelected: (_) => setState(() {
                        _modes = toggleInOrder(_modes, m, kWalkTransportModes);
                      }),
                    ),
                ],
              ),
              if (_modes.isEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  'Izberite vsaj eno; več jih je lahko.',
                  style: textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 16),
              TextField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Ime (neobvezno)',
                  border: OutlineInputBorder(),
                ),
                textInputAction: TextInputAction.next,
                maxLength: 200,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _notesController,
                decoration: const InputDecoration(
                  labelText: 'Opombe (neobvezno)',
                  border: OutlineInputBorder(),
                ),
                minLines: 2,
                maxLines: 4,
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        final confirm = await showDialog<bool>(
                          context: context,
                          builder: (_) => AlertDialog(
                            title: const Text('Zavrzi obhod?'),
                            content: const Text(
                              'Pot in zajete točke bodo izbrisane.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () =>
                                    Navigator.of(context).pop(false),
                                child: const Text('Prekliči'),
                              ),
                              TextButton(
                                onPressed: () =>
                                    Navigator.of(context).pop(true),
                                child: const Text('Zavrzi'),
                              ),
                            ],
                          ),
                        );
                        if (confirm != true) return;
                        if (!context.mounted) return;
                        Navigator.of(context).pop(
                          const EndWalkResult(discard: true),
                        );
                      },
                      child: const Text('Zavrzi'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      // TB-43: no save until the means of transport is chosen.
                      onPressed: _modes.isEmpty
                          ? null
                          : () {
                              final name = _nameController.text.trim();
                              final notes = _notesController.text.trim();
                              Navigator.of(context).pop(
                                EndWalkResult(
                                  discard: false,
                                  name: name.isEmpty ? null : name,
                                  notes: notes.isEmpty ? null : notes,
                                  transportModes: _modes,
                                ),
                              );
                            },
                      child: const Text('Shrani'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
