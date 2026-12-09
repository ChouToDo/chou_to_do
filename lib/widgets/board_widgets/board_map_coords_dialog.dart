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

import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/widgets/board_widgets/board_dialog_theme.dart';

class BoardMapCoordsResult {
  const BoardMapCoordsResult({
    required this.latitude,
    required this.longitude,
  });

  final double latitude;
  final double longitude;
}

Future<BoardMapCoordsResult?> showBoardMapCoordsDialog(
  BuildContext context, {
  required double initialLatitude,
  required double initialLongitude,
}) {
  return showDialog<BoardMapCoordsResult>(
    context: context,
    builder: (context) => _BoardMapCoordsDialog(
      initialLatitude: initialLatitude,
      initialLongitude: initialLongitude,
    ),
  );
}

class _BoardMapCoordsDialog extends StatefulWidget {
  const _BoardMapCoordsDialog({
    required this.initialLatitude,
    required this.initialLongitude,
  });

  final double initialLatitude;
  final double initialLongitude;

  @override
  State<_BoardMapCoordsDialog> createState() => _BoardMapCoordsDialogState();
}

class _BoardMapCoordsDialogState extends State<_BoardMapCoordsDialog> {
  late final TextEditingController _latController;
  late final TextEditingController _lngController;
  String? _error;

  @override
  void initState() {
    super.initState();
    _latController = TextEditingController(
      text: widget.initialLatitude.toStringAsFixed(5),
    );
    _lngController = TextEditingController(
      text: widget.initialLongitude.toStringAsFixed(5),
    );
  }

  @override
  void dispose() {
    _latController.dispose();
    _lngController.dispose();
    super.dispose();
  }

  void _apply() {
    final lat = double.tryParse(_latController.text.trim());
    final lng = double.tryParse(_lngController.text.trim());
    if (lat == null || lng == null) {
      setState(() => _error = 'Enter valid numbers for latitude and longitude.');
      return;
    }
    if (lat < -90 || lat > 90) {
      setState(() => _error = 'Latitude must be between -90 and 90.');
      return;
    }
    if (lng < -180 || lng > 180) {
      setState(() => _error = 'Longitude must be between -180 and 180.');
      return;
    }
    Navigator.of(context).pop(
      BoardMapCoordsResult(latitude: lat, longitude: lng),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: boardDialogTheme(Theme.of(context)),
      child: AlertDialog(
        backgroundColor: CustomColors.foreground,
        surfaceTintColor: Colors.transparent,
        title: Text('Map coordinates', style: TextStyle(color: CustomColors.text)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _latController,
            decoration: const InputDecoration(
              labelText: 'Latitude',
              hintText: 'e.g. 48.8584',
            ),
            keyboardType: const TextInputType.numberWithOptions(
              signed: true,
              decimal: true,
            ),
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _lngController,
            decoration: const InputDecoration(
              labelText: 'Longitude',
              hintText: 'e.g. 2.2945',
            ),
            keyboardType: const TextInputType.numberWithOptions(
              signed: true,
              decimal: true,
            ),
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _apply(),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: TextStyle(
                color: Theme.of(context).colorScheme.error,
                fontSize: 13,
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _apply,
          child: const Text('Apply'),
        ),
      ],
      ),
    );
  }
}
