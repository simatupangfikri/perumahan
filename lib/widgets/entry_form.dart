import 'package:flutter/material.dart';
import 'package:perumahan/app/services/auth_service.dart';
import 'route_guard.dart';

class EntryField {
  const EntryField(this.label,
      {this.value = '',
      this.maxLength,
      this.lines = 1,
      this.optional = false,
      this.password = false,
      this.date = false,
      this.past = false,
      this.validate});
  final String label;
  final String value;
  final int? maxLength;
  final int lines;
  final bool optional;
  final bool password;
  final bool date;
  final bool past;
  final String? Function(String)? validate;
}

Future<bool> editEntry(BuildContext context,
        {Widget? extra,
        String submit = 'Simpan',
        required String title,
        required List<EntryField> fields,
        required Future<void> Function(List<String>) save}) =>
    editEntryWithContext(context,
        extra: extra,
        submit: submit,
        title: title,
        fields: fields,
        save: (_, values) => save(values));

/// Use the form's own route for confirmations that follow a server preview.
Future<bool> editEntryWithContext(BuildContext context,
    {Widget? extra,
    String submit = 'Simpan',
    required String title,
    required List<EntryField> fields,
    required Future<void> Function(BuildContext, List<String>) save}) async {
  return await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => _EntryForm(
            submit: submit,
            extra: extra,
            title: title,
            fields: fields,
            save: save),
      )) ??
      false;
}

class _EntryForm extends StatefulWidget {
  const _EntryForm(
      {this.extra,
      required this.submit,
      required this.title,
      required this.fields,
      required this.save});
  final Widget? extra;
  final String submit;
  final String title;
  final List<EntryField> fields;
  final Future<void> Function(BuildContext, List<String>) save;
  @override
  State<_EntryForm> createState() => _EntryFormState();
}

class _EntryFormState extends State<_EntryForm> {
  final key = GlobalKey<FormState>();
  late final controllers =
      widget.fields.map((f) => TextEditingController(text: f.value)).toList();
  bool busy = false;
  String? error;
  @override
  void dispose() {
    for (final c in controllers) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> save() async {
    if (busy || !key.currentState!.validate()) return;
    if (!context.isCurrentRoute) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.save(context, [
        for (final (i, f) in widget.fields.indexed)
          f.password ? controllers[i].text : controllers[i].text.trim()
      ]);
      if (mounted) context.popIfCurrent(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = appError(e);
        });
      }
    }
  }

  Future<void> pickDate(TextEditingController controller, bool past) async {
    final now = DateUtils.dateOnly(DateTime.now());
    final date = await showDatePicker(
        context: context,
        initialDate: DateTime.tryParse(controller.text) ?? now,
        firstDate: past ? DateTime(1900) : now,
        lastDate: DateTime(now.year + 2, 12, 31));
    if (mounted && date != null) {
      controller.text = date.toIso8601String().substring(0, 10);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: SafeArea(
            child: Form(
                key: key,
                child: ListView(padding: const EdgeInsets.all(20), children: [
                  for (final (i, field) in widget.fields.indexed)
                    Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: TextFormField(
                          controller: controllers[i],
                          enabled: !busy,
                          obscureText: field.password,
                          maxLines: field.lines,
                          maxLength: field.maxLength,
                          readOnly: field.date,
                          onTap: field.date
                              ? () => pickDate(controllers[i], field.past)
                              : null,
                          decoration: InputDecoration(
                              labelText: field.label,
                              alignLabelWithHint: field.lines > 1),
                          validator: (raw) {
                            final value = field.password
                                ? (raw ?? '')
                                : (raw ?? '').trim();
                            if (!field.optional && value.isEmpty) {
                              return 'Isi ${field.label.toLowerCase()}.';
                            }
                            return field.validate?.call(value);
                          },
                        )),
                  if (widget.extra != null)
                    AbsorbPointer(absorbing: busy, child: widget.extra!),
                  if (error != null)
                    Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(error!,
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.error))),
                  ElevatedButton(
                      onPressed: busy ? null : save,
                      child: Text(busy ? 'Menyimpan…' : widget.submit)),
                ]))),
      ));
}
