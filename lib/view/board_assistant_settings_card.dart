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

import 'package:chou_to_do_core/assistant/board_assistant_api_key_store.dart';
import 'package:chou_to_do_core/controller/app_controllers.dart';
import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/utils/custom_text_size.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class BoardAssistantSettingsCard extends ConsumerStatefulWidget {
  const BoardAssistantSettingsCard({super.key});

  @override
  ConsumerState<BoardAssistantSettingsCard> createState() =>
      _BoardAssistantSettingsCardState();
}

class _BoardAssistantSettingsCardState
    extends ConsumerState<BoardAssistantSettingsCard> {
  static final Uri _studioUri = Uri.parse('https://aistudio.google.com/apikey');

  final BoardAssistantApiKeyStore _store = BoardAssistantApiKeyStore();
  final TextEditingController _key = TextEditingController();
  bool _obscured = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _key.text = _store.read() ?? '';
    _key.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final trimmed = _key.text.trim();
    setState(() => _saving = true);
    try {
      if (trimmed.isEmpty) {
        await _store.clear();
      } else {
        await _store.write(trimmed);
      }
      _key.text = _store.read() ?? '';
      ref.read(boardAssistantController).notifyApiKeyChanged();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            trimmed.isEmpty
                ? 'Gemini API key cleared.'
                : 'Gemini API key saved on this device.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _clear() async {
    setState(() => _saving = true);
    try {
      await _store.clear();
      _key.clear();
      ref.read(boardAssistantController).notifyApiKeyChanged();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gemini API key cleared.')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _openStudio() async {
    try {
      await launchUrl(_studioUri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('Could not open Google AI Studio: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
              Icons.auto_awesome,
              color: CustomColors.signature,
              size: 22,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Board assistant',
                style: TextStyle(
                  color: CustomColors.text,
                  fontSize: CustomTextSize.size18(context: context),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            TextButton.icon(
              key: const Key('board-assistant-key-save'),
              onPressed: _saving ? null : _save,
              icon: Icon(
                Icons.check_rounded,
                color: CustomColors.signature,
                size: 18,
              ),
              label: Text(
                'Save',
                style: TextStyle(
                  color: CustomColors.signature,
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: TextButton.styleFrom(
                backgroundColor: CustomColors.signature.withValues(alpha: 0.15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          'Paste your own Gemini API key from Google AI Studio. It stays on this '
          'device. Chou To Do does not upload it.',
          style: TextStyle(
            color: CustomColors.textDimmed,
            fontSize: CustomTextSize.size13(context: context),
            height: 1.4,
          ),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            key: const Key('board-assistant-open-studio'),
            onPressed: _openStudio,
            child: Text(
              'Get a key at aistudio.google.com/apikey',
              style: TextStyle(color: CustomColors.signature),
            ),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          key: const Key('board-assistant-api-key'),
          controller: _key,
          obscureText: _obscured,
          enabled: !_saving,
          autocorrect: false,
          enableSuggestions: false,
          style: TextStyle(color: CustomColors.text),
          decoration: InputDecoration(
            hintText: 'AIza…',
            hintStyle: TextStyle(color: CustomColors.textDimmed),
            filled: true,
            fillColor: CustomColors.foreground,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            suffixIcon: IconButton(
              tooltip: _obscured ? 'Show key' : 'Hide key',
              onPressed: () => setState(() => _obscured = !_obscured),
              icon: Icon(
                _obscured ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                color: CustomColors.textDimmed,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            key: const Key('board-assistant-key-clear'),
            onPressed: _saving || _key.text.isEmpty ? null : _clear,
            child: Text(
              'Clear',
              style: TextStyle(color: CustomColors.warning),
            ),
          ),
        ),
      ],
    );
  }
}
