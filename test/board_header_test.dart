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
import 'package:chou_to_do_core/controller/app_controllers.dart';
import 'package:chou_to_do_core/controller/board_controller/controller_board.dart';
import 'package:chou_to_do_core/controller/image_controller/image_asset_service.dart';
import 'package:chou_to_do_core/controller/video_controller/video_asset_service.dart';
import 'package:chou_to_do_core/controller/voice_controller/voice_audio_service.dart';
import 'package:chou_to_do_core/model/board/board_geometry_model.dart';
import 'package:chou_to_do_core/model/board/board_header_model.dart';
import 'package:chou_to_do_core/model/board/board_item_map_codec.dart';
import 'package:chou_to_do_core/view/whiteboard_view.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('header text is larger than note text and round-trips', () {
    expect(
      BoardGeometryModel.headerFontSize,
      greaterThan(BoardGeometryModel.itemTextFontSize * 2),
    );

    final board = ControllerBoard(enablePersistence: false);
    const viewport = Size(800, 600);
    board.syncViewport(viewport);
    board.addHeader(viewport);
    final header = board.headers.single;
    expect(header.text, isEmpty);
    expect(
      header.size,
      BoardGeometryModel.headerItemSizeFor(viewport),
    );

    board.updateHeaderText(header.id, 'Monday');
    expect(board.headers.single.text, 'Monday');
    expect(
      board.headers.single.size,
      BoardGeometryModel.headerFittedSize('Monday', viewport: viewport),
    );

    const accent = Color(0xFF4CD7F6);
    board.updateHeaderTextColor(header.id, accent.toARGB32());
    expect(board.headers.single.textColor, accent);

    final map = BoardItemMapCodec.itemToMap(board.headers.single);
    expect(map['type'], 'header');
    expect(map['text'], 'Monday');
    expect(map['textColorValue'], accent.toARGB32());
    final restored = BoardItemMapCodec.itemFromMap(map, id: header.id);
    expect(restored, isA<BoardHeaderModel>());
    expect((restored as BoardHeaderModel).text, 'Monday');
    expect(BoardItemMapCodec.displayName(restored), 'Header');
  });

  testWidgets('a header on the board paints bold display type', (tester) async {
    final container = ProviderContainer(
      overrides: [
        boardController.overrideWith(
          (ref) => ControllerBoard(enablePersistence: false),
        ),
        voiceAudioServiceProvider.overrideWithValue(FakeVoiceAudioService()),
        imageAssetServiceProvider.overrideWithValue(FakeImageAssetService()),
        videoAssetServiceProvider.overrideWithValue(FakeVideoAssetService()),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: WhiteboardView()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 1));

    final viewport = tester.getSize(find.byType(WhiteboardView));
    final board = container.read(boardController);
    board.addHeader(viewport);
    await tester.pump(const Duration(milliseconds: 1));

    final header = board.headers.single;
    final text = tester.widget<Text>(
      find.byKey(ValueKey('header-text-${header.id}')),
    );
    expect(text.data, BoardGeometryModel.headerPlaceholder);
    expect(text.style!.fontSize, BoardGeometryModel.headerFontSize);
    expect(text.style!.fontWeight, FontWeight.w700);
    expect(
      text.style!.fontSize!,
      greaterThan(BoardGeometryModel.itemTextFontSize),
    );
  });
}
