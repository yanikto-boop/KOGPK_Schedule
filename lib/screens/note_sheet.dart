import 'package:flutter/material.dart';
import '../services/notes.dart';
import '../services/widget_service.dart';
import '../theme.dart';

Future<void> editNote(
    BuildContext context, String? date, String subject) async {
  final saved = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: AppColors.surface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => _NoteSheet(date: date, subject: subject),
  );
  // заметка видна и в уведомлении со следующей парой
  if (saved == true) WidgetService.refresh().catchError((_) {});
}

/// Строка заметки под парой; пустая, если заметки нет.
class NoteLine extends StatelessWidget {
  final String? date;
  final String subject;
  const NoteLine({super.key, required this.date, required this.subject});

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<Map<String, String>>(
        valueListenable: NotesService.items,
        builder: (_, _, _) {
          final note = NotesService.text(date, subject);
          if (note.isEmpty) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('📝 $note',
                style: TextStyle(
                    color: AppColors.yellow, fontSize: 12.5, height: 1.3)),
          );
        },
      );
}

class _NoteSheet extends StatefulWidget {
  final String? date;
  final String subject;
  const _NoteSheet({required this.date, required this.subject});
  @override
  State<_NoteSheet> createState() => _NoteSheetState();
}

class _NoteSheetState extends State<_NoteSheet> {
  late final _once = TextEditingController(
      text: NotesService.once(widget.date, widget.subject));
  late final _always =
      TextEditingController(text: NotesService.always(widget.subject));

  @override
  void dispose() {
    _once.dispose();
    _always.dispose();
    super.dispose();
  }

  Widget _field(TextEditingController c, String label, {bool focus = false}) =>
      Padding(
        padding: const EdgeInsets.only(top: 12),
        child: TextField(
          controller: c,
          autofocus: focus,
          maxLength: 120,
          minLines: 1,
          maxLines: 3,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: label,
            counterText: '',
            filled: true,
            fillColor: AppColors.surface2,
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 16, 20, MediaQuery.of(context).viewInsets.bottom + 16),
      child: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.subject,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 16)),
              if (widget.date != null)
                _field(_once, 'Только на эту пару', focus: true),
              _field(_always, 'На все пары этого предмета'),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: () async {
                    await NotesService.save(widget.date, widget.subject,
                        once: _once.text, always: _always.text);
                    if (context.mounted) Navigator.pop(context, true);
                  },
                  child: const Text('Сохранить'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
