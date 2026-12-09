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

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chou_to_do_core/controller/board_controller/controller_board.dart';
import 'package:chou_to_do_core/model/board/board_geometry_model.dart';
import 'package:chou_to_do_core/model/board/board_note_model.dart';
import 'package:chou_to_do_core/model/board/board_page_geometry.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_widget_bar.dart';

void main() {
  const viewport = Size(800, 600);
  final page = BoardPageGeometry.defaultPageBounds(viewport);

  test('widget bar width matches page pan inset', () {
    expect(BoardPageGeometry.widgetBarWidth, BoardWidgetBar.width);
  });

  test('growPageToFit expands and never shrinks', () {
    const start = Rect.fromLTWH(0, 0, 2400, 1800);
    final grown = BoardPageGeometry.growPageToFit(
      start,
      const Rect.fromLTWH(2500, 100, 200, 120),
      40,
    );
    expect(grown.left, start.left);
    expect(grown.top, start.top);
    expect(grown.right, greaterThan(2700));
    expect(grown.bottom, start.bottom);

    final shrunkAttempt = BoardPageGeometry.growPageToFit(
      grown,
      const Rect.fromLTWH(10, 10, 20, 20),
      0,
    );
    expect(shrunkAttempt, grown);
  });

  test('itemUnionBounds includes far items and does not trim outliers', () {
    final items = [
      BoardNoteModel(
        id: 'near',
        position: Offset.zero,
        size: const Size(100, 80),
        text: '',
      ),
      BoardNoteModel(
        id: 'far',
        position: const Offset(9000, 4000),
        size: const Size(200, 120),
        text: '',
      ),
    ];
    final union = BoardPageGeometry.itemUnionBounds(items);
    expect(union.left, 0);
    expect(union.top, 0);
    expect(union.right, 9200);
    expect(union.bottom, 4120);
  });

  test('resolvePage covers far items when no page was saved', () {
    final items = [
      BoardNoteModel(
        id: 'far',
        position: const Offset(8000, 5000),
        size: const Size(240, 160),
        text: '',
      ),
    ];
    final resolved = BoardPageGeometry.resolvePage(
      saved: null,
      items: items,
      viewport: viewport,
    );
    expect(resolved.left, lessThan(8000));
    expect(resolved.top, lessThan(5000));
    expect(resolved.right, greaterThan(8240));
    expect(resolved.bottom, greaterThan(5160));
  });

  test('clampToPage stops infinite pan when zoomed in', () {
    const camera = BoardGeometryModel(pan: Offset(-20000, 15000), scale: 1);
    final clamped = BoardPageGeometry.clampToPage(
      camera: camera,
      viewport: viewport,
      page: page,
    );
    expect(
      BoardPageGeometry.cameraShowsPage(
        camera: clamped,
        viewport: viewport,
        page: page,
      ),
      isTrue,
    );
    expect(clamped.pan.dx.abs(), lessThan(20000));
    expect(clamped.pan.dy.abs(), lessThan(15000));
  });

  test('clampToPage floors zoom so the page stays visible', () {
    const camera = BoardGeometryModel(
      pan: Offset.zero,
      scale: BoardGeometryModel.minScale,
    );
    final clamped = BoardPageGeometry.clampToPage(
      camera: camera,
      viewport: viewport,
      page: page,
    );
    final minScale = BoardPageGeometry.minScaleForPage(
      viewport: viewport,
      page: page,
    );
    expect(clamped.scale, closeTo(minScale, 0.0001));
    expect(clamped.scale, greaterThan(BoardGeometryModel.minScale));
    expect(
      BoardPageGeometry.cameraShowsPage(
        camera: clamped,
        viewport: viewport,
        page: page,
      ),
      isTrue,
    );
  });

  test('cameraFittingContent includes every widget in the union', () {
    final items = [
      BoardNoteModel(
        id: 'a',
        position: const Offset(5000, 3000),
        size: const Size(200, 160),
        text: '',
      ),
      BoardNoteModel(
        id: 'b',
        position: const Offset(5400, 3200),
        size: const Size(180, 140),
        text: '',
      ),
    ];
    final camera = BoardPageGeometry.cameraFittingContent(
      items: items,
      viewport: viewport,
    );
    expect(
      BoardPageGeometry.cameraShowsAnyItem(
        camera: camera,
        viewport: viewport,
        items: items,
      ),
      isTrue,
    );
    for (final item in items) {
      expect(
        camera.itemVisibleOnScreen(
          position: item.position,
          size: item.size,
          viewport: viewport,
        ),
        isTrue,
      );
    }
  });

  test('cameraFittingPage frames the page inside the canvas', () {
    final fitted = BoardPageGeometry.cameraFittingPage(
      viewport: viewport,
      page: page,
    );
    expect(fitted.scale, BoardPageGeometry.minScaleForPage(
      viewport: viewport,
      page: page,
    ));
    expect(
      BoardPageGeometry.cameraShowsPage(
        camera: fitted,
        viewport: viewport,
        page: page,
      ),
      isTrue,
    );
  });

  test('controller pan cannot leave the page', () {
    final board = ControllerBoard();
    board.syncViewport(viewport);
    final before = board.pageBounds;
    board.panBy(const Offset(-3500, 4200));
    expect(
      BoardPageGeometry.cameraShowsPage(
        camera: board.camera,
        viewport: board.syncedViewport,
        page: board.pageBounds,
      ),
      isTrue,
    );
    expect(board.pageBounds, before);
  });

  test('dragging past the edge grows the page', () {
    final board = ControllerBoard();
    board.syncViewport(viewport);
    board.addNote(viewport);
    final note = board.notes.single;
    final startPage = board.pageBounds;
    board.moveItem(note.id, const Offset(5000, 80));
    board.finishMoveItem(note.id);
    expect(board.pageBounds.right, greaterThan(startPage.right));
    expect(board.pageBounds.right, greaterThan(board.notes.single.position.dx));
  });
}
