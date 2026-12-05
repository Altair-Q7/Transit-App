import 'dart:convert';
import 'package:flutter/material.dart';
import '../../../data/models.dart';
import '../../../shared/app_scope.dart';
import 'form_page.dart';

class CrewFormScreen extends StatefulWidget {
  const CrewFormScreen({super.key, this.member});
  final CrewMember? member;
  @override
  State<CrewFormScreen> createState() => _CrewFormScreenState();
}

class _CrewFormScreenState extends State<CrewFormScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name, _phone, _password;
  late String _role;
  bool _hidden = true;
  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.member?.name);
    _phone = TextEditingController(text: widget.member?.phone);
    _password = TextEditingController();
    _role = widget.member?.role ?? 'driver';
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final editing = widget.member != null;
    return FleetFormPage(
      title: editing ? 'Edit crew member' : 'Add crew member',
      saveLabel: editing ? 'Save crew member' : 'Create crew account',
      formKey: _form,
      onSave: () async {
        if (editing) {
          await app.updateCrew(
            widget.member!.id,
            name: _name.text.trim(),
            phone: _phone.text.trim(),
            role: _role,
            password: _password.text.isEmpty ? null : _password.text,
          );
        } else {
          await app.createCrew(
            _name.text.trim(),
            _phone.text.trim(),
            _password.text,
            role: _role,
          );
        }
      },
      children: [
        Text(
          editing
              ? 'Update contact details or set a new password when needed.'
              : 'Share the phone number and initial password privately with your crew member.',
        ),
        const SizedBox(height: 24),
        TextFormField(
          controller: _name,
          maxLength: 255,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Full name',
            prefixIcon: Icon(Icons.person_outline),
          ),
          validator: requiredText,
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          maxLength: 32,
          decoration: const InputDecoration(
            labelText: 'Phone number',
            helperText: 'Used to sign in to the crew app.',
            prefixIcon: Icon(Icons.phone_outlined),
          ),
          validator: (value) => (value?.trim().length ?? 0) < 5
              ? 'Enter at least 5 characters'
              : null,
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          initialValue: _role,
          decoration: const InputDecoration(
            labelText: 'Crew role',
            prefixIcon: Icon(Icons.badge_outlined),
          ),
          items: const [
            DropdownMenuItem(value: 'driver', child: Text('Driver')),
            DropdownMenuItem(value: 'conductor', child: Text('Conductor')),
          ],
          onChanged: (value) {
            if (value != null) setState(() => _role = value);
          },
        ),
        const SizedBox(height: 24),
        TextFormField(
          controller: _password,
          obscureText: _hidden,
          maxLength: 72,
          enableSuggestions: false,
          autocorrect: false,
          decoration: InputDecoration(
            labelText: editing ? 'New password (optional)' : 'Initial password',
            helperText: editing
                ? 'Leave blank to keep the current password.'
                : 'Use at least 8 characters.',
            prefixIcon: const Icon(Icons.lock_outline),
            suffixIcon: IconButton(
              tooltip: _hidden ? 'Show password' : 'Hide password',
              onPressed: () => setState(() => _hidden = !_hidden),
              icon: Icon(
                _hidden
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            ),
          ),
          validator: (value) {
            if (editing && (value == null || value.isEmpty)) return null;
            if ((value?.length ?? 0) < 8) {
              return 'Use at least 8 characters';
            }
            if (utf8.encode(value!).length > 72) {
              return 'Use at most 72 UTF-8 bytes';
            }
            return null;
          },
        ),
      ],
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }
}
