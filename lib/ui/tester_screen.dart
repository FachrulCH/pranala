import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app.dart';
import '../models/models.dart';
import '../services/link_launcher.dart';
import 'actions.dart';
import 'dialogs.dart';
import 'test_id.dart';

/// Type or paste a deeplink, open it, and reuse links from history.
class TesterScreen extends StatefulWidget {
  const TesterScreen({super.key, required this.services});

  final AppServices services;

  @override
  State<TesterScreen> createState() => _TesterScreenState();
}

class _TesterScreenState extends State<TesterScreen> {
  final _input = TextEditingController();
  final _focus = FocusNode();
  String? _error;

  AppServices get _services => widget.services;

  @override
  void initState() {
    super.initState();
    _input.addListener(() {
      // Rebuild for the suffix icon and drop a stale error while typing.
      setState(() => _error = null);
    });
  }

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _openInput() async {
    final link = _input.text.trim();
    final error = validateDeeplink(link);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    if (_input.text != link) _input.text = link;
    await openLink(context, _services, link);
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (text == null || text.isEmpty) {
      if (mounted) showMessage(context, 'Clipboard is empty');
      return;
    }
    _input.text = text;
    _input.selection = TextSelection.collapsed(offset: text.length);
  }

  Future<void> _saveInput() async {
    final link = _input.text.trim();
    final error = validateDeeplink(link);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    await saveLinkAsBookmark(context, _services, link: link);
  }

  Future<void> _clearHistory() async {
    final ok = await confirm(
      context,
      title: 'Clear history?',
      message: 'This removes every link from history. Bookmarks are kept.',
      action: 'Clear',
    );
    if (ok) await _services.history.clear();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Pranala')),
      body: ListenableBuilder(
        listenable: Listenable.merge([_services.history, _services.bookmarks]),
        builder: (context, _) {
          final entries = _services.history.entries;
          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
                sliver: SliverList.list(children: [
                  TestId(
                    'deeplink-input',
                    child: TextField(
                      key: const Key('deeplink-input'),
                      controller: _input,
                      focusNode: _focus,
                      keyboardType: TextInputType.url,
                      textInputAction: TextInputAction.go,
                      autocorrect: false,
                      enableSuggestions: false,
                      onSubmitted: (_) => _openInput(),
                      decoration: InputDecoration(
                        labelText: 'Deeplink',
                        hintText: 'myapp://path or https://example.com',
                        errorText: _error,
                        suffixIcon: _input.text.isEmpty
                            ? TestId(
                                'paste-button',
                                child: IconButton(
                                  tooltip: 'Paste',
                                  icon: const Icon(Icons.content_paste),
                                  onPressed: _paste,
                                ),
                              )
                            : TestId(
                                'clear-input-button',
                                child: IconButton(
                                  tooltip: 'Clear',
                                  icon: const Icon(Icons.cancel),
                                  onPressed: () {
                                    _input.clear();
                                    _focus.requestFocus();
                                  },
                                ),
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          key: const Key('open-button'),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(52),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          onPressed: _openInput,
                          icon: const Icon(Icons.open_in_new),
                          label: const Text(
                            'OPEN DEEPLINK',
                            style: TextStyle(letterSpacing: 1.2),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      TestId(
                        'save-input-button',
                        child: IconButton.filledTonal(
                          key: const Key('save-input-button'),
                          tooltip: 'Save to bookmarks',
                          iconSize: 26,
                          style: IconButton.styleFrom(
                            minimumSize: const Size(52, 52),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          onPressed: _saveInput,
                          icon: const Icon(Icons.bookmark_add_outlined),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'History',
                          style: theme.textTheme.headlineSmall,
                          semanticsLabel: 'History',
                        ),
                      ),
                      if (entries.isNotEmpty)
                        TestId(
                          'clear-history-button',
                          child: IconButton(
                            tooltip: 'Clear history',
                            icon: const Icon(Icons.delete_sweep_outlined),
                            onPressed: _clearHistory,
                          ),
                        ),
                    ],
                  ),
                ]),
              ),
              if (entries.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                      'Links you open appear here.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  sliver: SliverList.separated(
                    itemCount: entries.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, i) => _HistoryRow(
                      entry: entries[i],
                      bookmarked: _services.bookmarks.isBookmarked(entries[i].link),
                      onTap: () {
                        _input.text = entries[i].link;
                        _input.selection =
                            TextSelection.collapsed(offset: entries[i].link.length);
                      },
                      onCopy: () => copyLink(context, entries[i].link),
                      onSave: () =>
                          saveLinkAsBookmark(context, _services, link: entries[i].link),
                      onDelete: () => _services.history.remove(entries[i].link),
                      onOpen: () => openLink(context, _services, entries[i].link),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    required this.entry,
    required this.bookmarked,
    required this.onTap,
    required this.onCopy,
    required this.onSave,
    required this.onDelete,
    required this.onOpen,
  });

  final HistoryEntry entry;
  final bool bookmarked;
  final VoidCallback onTap;
  final VoidCallback onCopy;
  final VoidCallback onSave;
  final VoidCallback onDelete;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // A soft lime tint, like the tinted rows of the classic tester.
    final tint = theme.brightness == Brightness.light ? 0.45 : 0.25;
    final background = Color.alphaBlend(pranalaSeed.withOpacity(tint), scheme.surface);
    final foreground = scheme.onSurface;
    return TestId(
      'history-row',
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
            child: Row(
              children: [
                Expanded(
                  child: Tooltip(
                    message: 'Put in the input field',
                    child: Text(
                      entry.link,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: foreground),
                    ),
                  ),
                ),
                TestId(
                  'history-copy',
                  child: IconButton(
                    tooltip: 'Copy',
                    color: foreground,
                    icon: const Icon(Icons.copy),
                    onPressed: onCopy,
                  ),
                ),
                TestId(
                  bookmarked ? 'history-save-again' : 'history-save',
                  child: IconButton(
                    tooltip: bookmarked ? 'Save to bookmarks again' : 'Save to bookmarks',
                    color: foreground,
                    icon: Icon(bookmarked ? Icons.bookmark : Icons.bookmark_add_outlined),
                    onPressed: onSave,
                  ),
                ),
                TestId(
                  'history-delete',
                  child: IconButton(
                    tooltip: 'Delete from history',
                    color: foreground,
                    icon: const Icon(Icons.delete_outline),
                    onPressed: onDelete,
                  ),
                ),
                TestId(
                  'history-open',
                  child: IconButton(
                    tooltip: 'Open',
                    color: foreground,
                    icon: const Icon(Icons.play_arrow),
                    onPressed: onOpen,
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
