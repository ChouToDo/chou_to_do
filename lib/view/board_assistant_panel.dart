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
import 'package:flutter/services.dart';
import 'package:chou_to_do_core/assistant/board_assistant_parser.dart';
import 'package:chou_to_do_core/controller/board_assistant_controller/controller_board_assistant.dart';
import 'package:chou_to_do_core/controller/app_controllers.dart';
import 'package:chou_to_do_core/utils/custom_colors.dart';
import 'package:chou_to_do_core/widgets/app_shell_actions.dart';

class BoardAssistantPanel extends ConsumerStatefulWidget {
  const BoardAssistantPanel({super.key});

  @override
  ConsumerState<BoardAssistantPanel> createState() =>
      _BoardAssistantPanelState();
}

class _BoardAssistantPanelState extends ConsumerState<BoardAssistantPanel> {
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  bool? _lastSignedIn;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(boardAssistantController).attachWorkspace(
            ref.read(boardController).workspaceId,
          );
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final signedIn = AppShellActions.maybeOf(context)?.isSignedIn ?? false;
    final becameSignedIn = _lastSignedIn == false && signedIn;
    _lastSignedIn = signedIn;
    if (!becameSignedIn) return;
    ref.read(boardAssistantController).attachWorkspace(
          ref.read(boardController).workspaceId,
          force: true,
        );
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _input.text;
    _input.clear();
    await ref.read(boardAssistantController).send(text);
    if (!_scroll.hasClients) return;
    await _scroll.animateTo(
      _scroll.position.maxScrollExtent,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String?>(
      boardController.select((board) => board.workspaceId),
      (previous, next) {
        ref.read(boardAssistantController).attachWorkspace(next);
      },
    );
    final assistant = ref.watch(boardAssistantController);
    final hasKey = assistant.hasApiKey;
    final inset = MediaQuery.viewInsetsOf(context).bottom;

    return Material(
      color: CustomColors.foreground,
      elevation: 8,
      shadowColor: CustomColors.background.withValues(alpha: 0.4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: CustomColors.text.withValues(alpha: 0.08),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.only(bottom: inset),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Row(
                children: [
                  Icon(Icons.auto_awesome, color: CustomColors.signature),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Board assistant',
                      style: TextStyle(
                        color: CustomColors.text,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  _ModeToggle(
                    mode: assistant.mode,
                    enabled: !assistant.loading,
                    onChanged: (mode) =>
                        ref.read(boardAssistantController).setMode(mode),
                  ),
                ],
              ),
            ),
            Divider(
              height: 1,
              color: CustomColors.text.withValues(alpha: 0.12),
            ),
            Expanded(
              child: hasKey
                  ? _Conversation(
                      assistant: assistant,
                      scrollController: _scroll,
                    )
                  : _ApiKeyPrompt(
                      onOpenSettings: () {
                        Navigator.of(context).pushNamed('/SettingsView');
                      },
                    ),
            ),
            if (assistant.pending != null)
              _PendingEditBar(
                proposal: assistant.pending!,
                applying: assistant.loading,
                onApply: () =>
                    ref.read(boardAssistantController).applyPending(),
                onDiscard: assistant.loading
                    ? null
                    : () => ref.read(boardAssistantController).discardPending(),
              ),
            if (assistant.error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  assistant.error!,
                  style: TextStyle(
                    color: CustomColors.warning,
                    fontSize: 13,
                  ),
                ),
              ),
            if (hasKey)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Focus(
                        onKeyEvent: (node, event) {
                          if (event is! KeyDownEvent ||
                              event.logicalKey != LogicalKeyboardKey.enter) {
                            return KeyEventResult.ignored;
                          }
                          if (HardwareKeyboard.instance.isShiftPressed) {
                            return KeyEventResult.ignored;
                          }
                          if (assistant.loading) {
                            return KeyEventResult.handled;
                          }
                          _send();
                          return KeyEventResult.handled;
                        },
                        child: TextField(
                          key: const Key('board-assistant-input'),
                          controller: _input,
                          minLines: 1,
                          maxLines: 4,
                          enabled: !assistant.loading,
                          textInputAction: TextInputAction.send,
                          style: TextStyle(color: CustomColors.text),
                          decoration: InputDecoration(
                            hintText: assistant.mode == BoardAssistantMode.ask
                                ? 'Ask about this board'
                                : 'Ask to chat, create, or edit widgets',
                            hintStyle: TextStyle(color: CustomColors.textDimmed),
                            filled: true,
                            fillColor: CustomColors.cardSurface,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                          ),
                          onSubmitted: (_) => _send(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      key: const Key('board-assistant-send'),
                      tooltip: 'Send',
                      onPressed: assistant.loading ? null : _send,
                      icon: assistant.loading
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: CustomColors.signature,
                              ),
                            )
                          : Icon(Icons.send, color: CustomColors.signature),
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

class _ApiKeyPrompt extends StatelessWidget {
  const _ApiKeyPrompt({required this.onOpenSettings});

  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'Add your Gemini API key in Settings.',
            textAlign: TextAlign.center,
            style: TextStyle(color: CustomColors.text),
          ),
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('board-assistant-open-settings'),
            onPressed: onOpenSettings,
            style: FilledButton.styleFrom(
              backgroundColor: CustomColors.signature,
              foregroundColor: CustomColors.background,
            ),
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
  }
}

class _Conversation extends StatelessWidget {
  const _Conversation({
    required this.assistant,
    required this.scrollController,
  });

  final ControllerBoardAssistant assistant;
  final ScrollController scrollController;

  @override
  Widget build(BuildContext context) {
    if (assistant.messages.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Text(
          assistant.mode == BoardAssistantMode.ask
              ? 'Ask about this board. Switch to Agent to create or edit widgets.'
              : 'Chat about this board, then confirm before widgets are created or edited.',
          style: TextStyle(color: CustomColors.textDimmed, height: 1.4),
        ),
      );
    }
    return ListView.builder(
      controller: scrollController,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      itemCount: assistant.messages.length,
      itemBuilder: (context, index) {
        final message = assistant.messages[index];
        return Align(
          alignment:
              message.fromUser ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            constraints: const BoxConstraints(maxWidth: 280),
            decoration: BoxDecoration(
              color: message.fromUser
                  ? CustomColors.signature.withValues(alpha: 0.18)
                  : CustomColors.cardSurface,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              message.text,
              style: TextStyle(color: CustomColors.text, height: 1.35),
            ),
          ),
        );
      },
    );
  }
}

class _ModeToggle extends StatelessWidget {
  const _ModeToggle({
    required this.mode,
    required this.enabled,
    required this.onChanged,
  });

  final BoardAssistantMode mode;
  final bool enabled;
  final ValueChanged<BoardAssistantMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: CustomColors.cardSurface,
        borderRadius: BorderRadius.circular(10),
      ),
      padding: const EdgeInsets.all(2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ModeChip(
            key: const Key('board-assistant-mode-ask'),
            label: 'Ask',
            selected: mode == BoardAssistantMode.ask,
            enabled: enabled,
            onTap: () => onChanged(BoardAssistantMode.ask),
          ),
          _ModeChip(
            key: const Key('board-assistant-mode-agent'),
            label: 'Agent',
            selected: mode == BoardAssistantMode.agent,
            enabled: enabled,
            onTap: () => onChanged(BoardAssistantMode.agent),
          ),
        ],
      ),
    );
  }
}

class _ModeChip extends StatelessWidget {
  const _ModeChip({
    super.key,
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? CustomColors.signature.withValues(alpha: 0.22)
              : null,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? CustomColors.signature : CustomColors.textDimmed,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}

class _PendingEditBar extends StatelessWidget {
  const _PendingEditBar({
    required this.proposal,
    required this.applying,
    required this.onApply,
    required this.onDiscard,
  });

  final BoardAssistantProposal proposal;
  final bool applying;
  final VoidCallback onApply;
  final VoidCallback? onDiscard;

  @override
  Widget build(BuildContext context) {
    final lines = <String>[];
    if (proposal.edit.creates.isNotEmpty) {
      lines.add(
        'Create ${proposal.edit.creates.length} widget${proposal.edit.creates.length == 1 ? '' : 's'}',
      );
    }
    if (proposal.edit.updates.isNotEmpty) {
      lines.add(
        'Edit ${proposal.edit.updates.length} widget${proposal.edit.updates.length == 1 ? '' : 's'}',
      );
    }
    if (proposal.edit.deleteIds.isNotEmpty) {
      lines.add(
        'Delete ${proposal.edit.deleteIds.length} widget${proposal.edit.deleteIds.length == 1 ? '' : 's'}',
      );
    }
    if (proposal.edit.moveIds.isNotEmpty) {
      lines.add('Rearrange ${proposal.edit.moveIds.length} existing widget${proposal.edit.moveIds.length == 1 ? '' : 's'}');
    }
    if (proposal.edit.contentSorts.isNotEmpty) {
      lines.add('Sort lists on ${proposal.edit.contentSorts.length} widget${proposal.edit.contentSorts.length == 1 ? '' : 's'}');
    }
    final imageCount = proposal.edit.unresolvedImagePromptCount;
    if (imageCount > 0) {
      lines.add(
        applying
            ? 'Generating ${imageCount == 1 ? 'image' : '$imageCount images'}…'
            : 'Generate ${imageCount == 1 ? 'an image' : '$imageCount images'}',
      );
    }
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: CustomColors.cardSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: CustomColors.signature.withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                line,
                style: TextStyle(color: CustomColors.text, fontSize: 13),
              ),
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  key: const Key('board-assistant-discard'),
                  onPressed: onDiscard,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: CustomColors.text,
                    side: BorderSide(
                      color: CustomColors.text.withValues(alpha: 0.24),
                    ),
                  ),
                  child: const Text('Discard'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  key: const Key('board-assistant-apply'),
                  onPressed: applying ? null : onApply,
                  style: FilledButton.styleFrom(
                    backgroundColor: CustomColors.signature,
                    foregroundColor: CustomColors.background,
                  ),
                  child: const Text('Apply'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
