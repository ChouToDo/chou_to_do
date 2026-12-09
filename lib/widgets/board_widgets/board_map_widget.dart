// Copyright (C) 2026 Hanna Fahed and Leon Khalil
//
// This file is part of Chou To Do.
//
// Chou To Do is free software: you can redistribute it and/or modify
// it under the terms of the GNU General Public License as published by
// the Free Software Foundation, version 3 of the License.
//
// Chou To Do is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
// GNU General Public License for more details.
//
// You should have received a copy of the GNU General Public License
// along with Chou To Do. If not, see <https://www.gnu.org/licenses/>.

import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:chou_to_do_core/model/board/board_geometry_model.dart';
import 'package:chou_to_do_core/model/board/board_map_model.dart';
import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_item_widget.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_map_coords_dialog.dart';

class BoardMapWidget extends BoardItemWidget<BoardMapModel> {
  const BoardMapWidget({
    super.key,
    required BoardMapModel mapItem,
    required super.cameraScale,
    required super.onMove,
    required super.onMoveStart,
    required super.onMoveEnd,
    required super.onDelete,
    super.onContextSelect,
    super.onCopy,
    super.onCut,
    super.onPaste,
    super.canPaste,
    super.onDragGlobalMove,
    super.onLiveMove,
    super.onResize,
    super.onResizeStart,
    super.onResizeEnd,
    super.onResizeLiveSize,
    required this.onCoordinatesChanged,
    super.onEditingChanged,
    super.isBoardSelected,
    super.onSelectionTap,
  }) : super(item: mapItem);

  BoardMapModel get mapItem => item;

  /// When set, used instead of OSM network tiles (widget tests).
  static TileProvider? testTileProvider;

  final void Function({
    required double latitude,
    required double longitude,
    double? zoom,
  }) onCoordinatesChanged;

  @override
  BoardItemWidgetState<BoardMapModel, BoardMapWidget> createState() =>
      _BoardMapWidgetState();
}

class _BoardMapWidgetState
    extends BoardItemWidgetState<BoardMapModel, BoardMapWidget> {
  static const _footerHeight = 28.0;

  late final MapController _mapController;
  bool _focused = false;
  bool _showInteractHint = true;
  bool _coordsDialogOpen = false;

  @override
  bool get isSelected => _focused;

  @override
  bool get blockPointerWhenSelected => _focused;

  @override
  bool prepareForDrag() => allowsEditing && !_focused;

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant BoardMapWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final item = widget.mapItem;
    final old = oldWidget.mapItem;
    if (item.latitude != old.latitude ||
        item.longitude != old.longitude ||
        item.zoom != old.zoom) {
      _mapController.move(
        LatLng(item.latitude, item.longitude),
        item.zoom,
      );
    }
  }

  void _setFocused(bool value) {
    if (_focused == value) return;
    setState(() {
      _focused = value;
      if (value) _showInteractHint = false;
    });
    widget.onEditingChanged?.call(value);
  }

  @override
  void onTapOutside(PointerDownEvent event) {
    if (_focused) _setFocused(false);
  }

  @override
  void onContentTapAt(Offset local) {
    _setFocused(!_focused);
  }

  Future<void> _promptForCoordinates() async {
    if (!allowsEditing) return;
    if (_coordsDialogOpen) return;
    _coordsDialogOpen = true;
    widget.onEditingChanged?.call(true);
    final result = await showBoardMapCoordsDialog(
      context,
      initialLatitude: widget.mapItem.latitude,
      initialLongitude: widget.mapItem.longitude,
    );
    _coordsDialogOpen = false;
    if (!mounted) return;
    if (result != null) {
      widget.onCoordinatesChanged(
        latitude: result.latitude,
        longitude: result.longitude,
      );
      _mapController.move(
        LatLng(result.latitude, result.longitude),
        widget.mapItem.zoom,
      );
    }
    if (!_focused) {
      widget.onEditingChanged?.call(false);
    }
  }

  void _onMapTap(TapPosition _, LatLng point) {
    if (!allowsEditing || !_focused) return;
    widget.onCoordinatesChanged(
      latitude: point.latitude,
      longitude: point.longitude,
    );
  }

  void _onMapEvent(MapEvent event) {
    if (!_focused) return;
    if (event is! MapEventMove &&
        event is! MapEventRotate &&
        event is! MapEventScrollWheelZoom &&
        event is! MapEventFlingAnimation) {
      return;
    }
    final zoom = _mapController.camera.zoom;
    if (zoom == widget.mapItem.zoom) return;
    widget.onCoordinatesChanged(
      latitude: widget.mapItem.latitude,
      longitude: widget.mapItem.longitude,
      zoom: zoom,
    );
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (!_focused || event is! PointerScrollEvent) return;
    final delta = event.scrollDelta.dy;
    if (delta == 0) return;
    final factor = delta > 0 ? 1 / 1.08 : 1.08;
    final nextZoom = (_mapController.camera.zoom * factor)
        .clamp(2.0, 19.0);
    _mapController.move(
      _mapController.camera.center,
      nextZoom,
    );
    event.respond(allowPlatformDefault: false);
  }

  static String formatCoordinates(double latitude, double longitude) {
    return '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}';
  }

  @override
  Size constrainResizeSize({
    required Size startSize,
    required Offset totalDelta,
    required Size viewport,
  }) {
    return BoardGeometryModel.proportionalResizeSize(
      startSize: startSize,
      totalDelta: totalDelta,
      aspectRatio: widget.mapItem.resizeAspectRatio,
      viewport: viewport,
      imageItem: true,
    );
  }

  @override
  Widget buildContent(
    BuildContext context,
    double cardWidth,
    double cardHeight,
  ) {
    final scale = widget.cameraScale;
    final item = widget.mapItem;
    final pad = (cardWidth * 0.042).clamp(6.0, 14.0);
    final innerRadius = BoardItemWidget.innerRadiusFor(
      Size(cardWidth, cardHeight),
      pad,
    );
    final footerH = _footerHeight * scale;
    final pinPoint = LatLng(item.latitude, item.longitude);

    return KeyedSubtree(
      key: Key('map-body-${item.id}'),
      child: Padding(
        padding: EdgeInsets.fromLTRB(pad, pad, pad, pad * 0.65),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(innerRadius),
                  border: Border.all(
                    color: CustomColors.text.withValues(alpha: 0.08),
                    width: 1,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(innerRadius),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Listener(
                        onPointerSignal: _onPointerSignal,
                        child: IgnorePointer(
                          ignoring: !_focused,
                          child: FlutterMap(
                            mapController: _mapController,
                            options: MapOptions(
                              initialCenter: pinPoint,
                              initialZoom: item.zoom,
                              onTap: _onMapTap,
                              onMapEvent: _onMapEvent,
                              interactionOptions: InteractionOptions(
                                flags: _focused
                                    ? InteractiveFlag.all
                                    : InteractiveFlag.none,
                              ),
                            ),
                            children: [
                              TileLayer(
                                urlTemplate:
                                    'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                userAgentPackageName: 'chou_to_do',
                                tileProvider: BoardMapWidget.testTileProvider,
                              ),
                              MarkerLayer(
                                markers: [
                                  Marker(
                                    point: pinPoint,
                                    width: 32 * scale,
                                    height: 32 * scale,
                                    alignment: Alignment.topCenter,
                                    child: Icon(
                                      Icons.location_pin,
                                      size: 32 * scale,
                                      color: const Color(0xFFE53935),
                                    ),
                                  ),
                                ],
                              ),
                              RichAttributionWidget(
                                alignment: AttributionAlignment.bottomLeft,
                                attributions: const [
                                  TextSourceAttribution(
                                    '© OpenStreetMap contributors',
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (!_focused && _showInteractHint)
                        Positioned(
                          left: 8 * scale,
                          right: 8 * scale,
                          bottom: 8 * scale,
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.55),
                                borderRadius: BorderRadius.circular(8 * scale),
                              ),
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 8 * scale,
                                  vertical: 4 * scale,
                                ),
                                child: Text(
                                  'Tap to focus, then tap map to set pin',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize:
                                        BoardGeometryModel.itemTextFontSizeAt(
                                              scale,
                                            ) *
                                            0.75,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (_focused && !_coordsDialogOpen)
                        Positioned(
                          top: 6 * scale,
                          left: 6 * scale,
                          right: 6 * scale,
                          child: Material(
                            color: CustomColors.foreground,
                            elevation: 2,
                            shadowColor: Colors.black26,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10 * scale),
                              side: BorderSide(
                                color: BoardItemWidget.borderColor,
                              ),
                            ),
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 4 * scale,
                                vertical: 2 * scale,
                              ),
                              child: Row(
                                children: [
                                  _ToolbarTextButton(
                                    label: 'Done',
                                    scale: scale,
                                    onPressed: () => _setFocused(false),
                                  ),
                                  _ToolbarIconButton(
                                    icon: Icons.edit_outlined,
                                    tooltip: 'Edit coordinates',
                                    scale: scale,
                                    onPressed: () =>
                                        unawaited(_promptForCoordinates()),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(height: pad * 0.35),
            SizedBox(
              height: footerH,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 4 * scale),
                child: Row(
                  children: [
                    Icon(
                      Icons.place_outlined,
                      size: 14 * scale,
                      color: CustomColors.signature,
                    ),
                    SizedBox(width: 4 * scale),
                    Expanded(
                      child: Text(
                        formatCoordinates(item.latitude, item.longitude),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize:
                              BoardGeometryModel.itemTextFontSizeAt(scale) *
                                  0.78,
                          color: CustomColors.text,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => unawaited(_promptForCoordinates()),
                      tooltip: 'Edit coordinates',
                      iconSize: 16 * scale,
                      padding: EdgeInsets.all(4 * scale),
                      constraints: BoxConstraints(
                        minWidth: 26 * scale,
                        minHeight: 26 * scale,
                      ),
                      icon: Icon(
                        Icons.edit_outlined,
                        size: 16 * scale,
                        color: CustomColors.textDimmed,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ToolbarTextButton extends StatelessWidget {
  const _ToolbarTextButton({
    required this.label,
    required this.scale,
    required this.onPressed,
  });

  final String label;
  final double scale;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        padding: EdgeInsets.symmetric(horizontal: 8 * scale),
        minimumSize: Size(0, 32 * scale),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: BoardGeometryModel.itemTextFontSizeAt(scale) * 0.85,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _ToolbarIconButton extends StatelessWidget {
  const _ToolbarIconButton({
    required this.icon,
    required this.tooltip,
    required this.scale,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final double scale;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      iconSize: 18 * scale,
      padding: EdgeInsets.all(6 * scale),
      constraints: BoxConstraints(minWidth: 32 * scale, minHeight: 32 * scale),
      icon: Icon(icon, color: CustomColors.text),
    );
  }
}
