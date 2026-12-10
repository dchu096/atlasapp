import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/utils/format.dart';
import '../../../../data/models/file_entry.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/state_view.dart';
import '../file_view_model.dart';

class FilesView extends StatefulWidget {
  const FilesView({super.key, required this.viewModel});

  final FileViewModel viewModel;

  @override
  State<FilesView> createState() => _FilesViewState();
}

class _FilesViewState extends State<FilesView> {
  final Set<String> _selected = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => widget.viewModel.load(),
    );
  }

  FileViewModel get _vm => widget.viewModel;
  bool get _selecting => _selected.isNotEmpty;

  Future<void> _pickAndUpload() async {
    // file_picker 13.x: static call, empty list on cancel, bytes read on demand
    // rather than copied to a temp file first.
    final files = await FilePicker.pickFiles(
      dialogTitle: 'Upload to ${_vm.directory}',
    );
    if (files.isEmpty) return;
    final file = files.first;
    final bytes = await file.readAsBytes();
    await _vm.upload(file.name, bytes);
  }

  Future<void> _newFolder() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('New folder'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Folder name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name != null) await _vm.createFolder(name);
  }

  Future<void> _openFile(FileEntry entry) async {
    final path = joinPath(_vm.directory, entry.name);
    final contents = await _vm.readContents(path);
    if (!mounted || contents == null) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.95,
        builder: (context, controller) => _FileViewer(
          name: entry.name,
          contents: contents,
          scrollController: controller,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) => Stack(
        children: [
          Column(
            children: [
              _PathBar(
                crumbs: _vm.crumbs,
                onUp: _vm.isRoot ? null : _vm.up,
                onCrumb: _vm.openPath,
                onNewFolder: _newFolder,
              ),
              if (_vm.notice != null)
                MaterialBanner(
                  backgroundColor: AtlasColors.graphite100,
                  content: Text(_vm.notice!),
                  leading: const Icon(
                    Icons.info_outline,
                    color: AtlasColors.teal400,
                  ),
                  actions: [
                    TextButton(
                      onPressed: _vm.clearNotice,
                      child: const Text('Dismiss'),
                    ),
                  ],
                ),
              if (_vm.isUploading)
                LinearProgressIndicator(
                  value: _vm.uploadProgress,
                  minHeight: 3,
                  semanticsLabel: 'Uploading ${_vm.uploadingName}',
                ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () => _vm.load(silent: true),
                  child: StateView(
                    state: _vm.state,
                    message: _vm.errorMessage,
                    title: _vm.state == ViewState.empty ? 'Empty folder' : null,
                    emptyMessage: 'This folder has no files.',
                    onRetry: () => _vm.load(),
                    child: _list(),
                  ),
                ),
              ),
            ],
          ),
          Positioned(
            right: 18,
            bottom: 18,
            child: _selecting
                ? FloatingActionButton(
                    heroTag: 'files-delete',
                    onPressed: () async {
                      final names = _selected.toList();
                      _selected.clear();
                      setState(() {});
                      await _vm.delete(names);
                    },
                    backgroundColor: AtlasColors.danger,
                    foregroundColor: AtlasColors.graphite0,
                    child: const Icon(Icons.delete_outline),
                  )
                : FloatingActionButton(
                    heroTag: 'files-upload',
                    onPressed: _pickAndUpload,
                    tooltip: 'Upload to ${_vm.directory}',
                    backgroundColor: AtlasColors.teal400,
                    foregroundColor: AtlasColors.teal950,
                    child: const Icon(Icons.upload_file_rounded),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _list() {
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 96),
      itemCount: _vm.entries.length,
      itemBuilder: (context, index) {
        final entry = _vm.entries[index];
        final selected = _selected.contains(entry.name);
        return ListTile(
          selected: selected,
          selectedTileColor: AtlasColors.fillSelected,
          leading: Icon(
            entry.isDirectory
                ? Icons.folder_rounded
                : entry.isSymlink
                ? Icons.link_rounded
                : Icons.description_outlined,
            color: entry.isDirectory
                ? AtlasColors.teal400
                : AtlasColors.graphite600,
          ),
          title: Text(entry.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: entry.isDirectory
              ? null
              : Text(
                  '${formatBytes(entry.size)}'
                  '${entry.mode == null ? '' : '  ·  ${entry.mode}'}',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
          trailing: entry.isDirectory ? const Icon(Icons.chevron_right) : null,
          onTap: () {
            if (_selecting) {
              setState(
                () => selected
                    ? _selected.remove(entry.name)
                    : _selected.add(entry.name),
              );
              return;
            }
            if (entry.isDirectory) {
              _vm.openEntry(entry);
            } else {
              _openFile(entry);
            }
          },
          onLongPress: () => setState(
            () => selected
                ? _selected.remove(entry.name)
                : _selected.add(entry.name),
          ),
        );
      },
    );
  }
}

class _PathBar extends StatelessWidget {
  const _PathBar({
    required this.crumbs,
    required this.onUp,
    required this.onCrumb,
    required this.onNewFolder,
  });

  final List<(String label, String path)> crumbs;
  final VoidCallback? onUp;
  final Future<void> Function(String) onCrumb;
  final VoidCallback onNewFolder;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      padding: const EdgeInsets.only(left: 4, right: 4),
      decoration: const BoxDecoration(
        color: AtlasColors.graphite50,
        border: Border(bottom: BorderSide(color: AtlasColors.strokeCard)),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: onUp,
            icon: const Icon(Icons.arrow_upward_rounded),
            tooltip: 'Parent folder',
          ),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              reverse: true,
              child: Row(
                children: [
                  for (var i = 0; i < crumbs.length; i++) ...[
                    if (i > 0)
                      const Icon(
                        Icons.chevron_right,
                        size: 16,
                        color: AtlasColors.graphite500,
                      ),
                    TextButton(
                      onPressed: () => onCrumb(crumbs[i].$2),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(0, 36),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        crumbs[i].$1 == '/' ? 'root' : crumbs[i].$1,
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          IconButton(
            onPressed: onNewFolder,
            icon: const Icon(Icons.create_new_folder_outlined),
            tooltip: 'New folder',
          ),
        ],
      ),
    );
  }
}

class _FileViewer extends StatelessWidget {
  const _FileViewer({
    required this.name,
    required this.contents,
    required this.scrollController,
  });

  final String name;
  final String contents;
  final ScrollController scrollController;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: SingleChildScrollView(
            controller: scrollController,
            padding: const EdgeInsets.all(14),
            child: SelectableText(
              contents.isEmpty ? '(empty file)' : contents,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontFamilyFallback: ['Roboto Mono', 'Courier New', 'monospace'],
                fontSize: 12.5,
                height: 1.5,
                color: AtlasColors.graphite800,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
