// Copyright (C) 2026 Hanna Fahed and Leon Khalil
//
// This file is part of Chou To Do.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chou_to_do_core/model/board/board_note_model.dart';
import 'package:chou_to_do_core/utils/workspace_thumbnail_framing.dart';

BoardNoteModel _note({
  required String id,
  required Offset position,
  Size size = const Size(120, 80),
}) {
  return BoardNoteModel(
    id: id,
    position: position,
    size: size,
    text: '',
  );
}

void main() {
  group('WorkspaceThumbnailFraming.robustWorldBounds', () {
    test('tight cluster produces bounds around the cluster', () {
      final items = [
        _note(id: 'a', position: const Offset(0, 0)),
        _note(id: 'b', position: const Offset(140, 10)),
        _note(id: 'c', position: const Offset(80, 90)),
      ];
      final bounds = WorkspaceThumbnailFraming.robustWorldBounds(items);
      expect(bounds.left, lessThan(0));
      expect(bounds.right, greaterThan(260));
      expect(bounds.top, lessThan(0));
      expect(bounds.bottom, greaterThan(170));
      expect(bounds.width, lessThan(4000));
    });

    test('cluster plus far outlier keeps bounds on the cluster', () {
      final cluster = [
        _note(id: 'a', position: const Offset(0, 0)),
        _note(id: 'b', position: const Offset(140, 0)),
        _note(id: 'c', position: const Offset(70, 80)),
        _note(id: 'd', position: const Offset(0, 80)),
        _note(id: 'e', position: const Offset(140, 80)),
        _note(id: 'f', position: const Offset(70, 40)),
        _note(id: 'g', position: const Offset(100, 20)),
        _note(id: 'h', position: const Offset(40, 50)),
        _note(id: 'i', position: const Offset(110, 60)),
        _note(id: 'j', position: const Offset(30, 30)),
      ];
      final withOutlier = [
        ...cluster,
        _note(id: 'lonely', position: const Offset(5000, 5000)),
      ];

      final clusterBounds =
          WorkspaceThumbnailFraming.robustWorldBounds(cluster);
      final trimmedBounds =
          WorkspaceThumbnailFraming.robustWorldBounds(withOutlier);

      expect(trimmedBounds.width, lessThan(1000));
      expect(trimmedBounds.right, lessThan(500));
      expect(
        (trimmedBounds.center - clusterBounds.center).distance,
        lessThan(80),
      );
    });
  });
}