import 'package:flutter/material.dart';
import '../../data/app_state.dart';
import '../../data/models.dart';
import '../../shared/ui.dart';

/// Personal document submissions are restricted to the current staff account.
/// The school retains the separate verification decision.
class StaffDocumentsScreen extends StatelessWidget {
  const StaffDocumentsScreen({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) {
      final allowed = const [
        UserRole.driver,
        UserRole.attendant,
        UserRole.fleetManager,
      ].contains(state.role);
      final holder = allowed
          ? state.staff
                .where((person) => person.id == state.accountId)
                .firstOrNull
          : null;
      if (holder == null || holder.role != state.role) {
        return const AppPage(
          title: 'My documents',
          children: [
            EmptyState(
              title: 'Staff profile required',
              message:
                  'Personal document records are available only for your own staff account.',
              icon: Icons.lock_outline_rounded,
            ),
          ],
        );
      }
      return _StaffDocumentsForm(
        key: ValueKey(holder.id),
        state: state,
        holder: holder,
      );
    },
  );
}

class _StaffDocumentsForm extends StatefulWidget {
  const _StaffDocumentsForm({
    super.key,
    required this.state,
    required this.holder,
  });

  final AppState state;
  final StaffMember holder;

  @override
  State<_StaffDocumentsForm> createState() => _StaffDocumentsFormState();
}

class _StaffDocumentsFormState extends State<_StaffDocumentsForm> {
  final _form = GlobalKey<FormState>();
  late final _identity = TextEditingController(
    text: widget.holder.identityDocument,
  );
  late final _licence = TextEditingController(text: widget.holder.licence);
  late final _expiry = TextEditingController(
    text: widget.holder.licenceExpiry == null
        ? ''
        : _dateText(widget.holder.licenceExpiry!),
  );
  String? _error;
  bool _submitted = false;

  static const _invalidExpiry =
      'Enter a real licence expiry date in YYYY-MM-DD format.';

  static String _dateText(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';

  static DateTime? _parseDate(String input) {
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(input.trim());
    if (match == null) return null;
    final year = int.parse(match[1]!);
    final month = int.parse(match[2]!);
    final day = int.parse(match[3]!);
    final value = DateTime(year, month, day);
    return value.year == year && value.month == month && value.day == day
        ? value
        : null;
  }

  String? _expiryError(String? input) {
    final value = _parseDate(input ?? '');
    if (value == null) return _invalidExpiry;
    final today = widget.state.today;
    if (!value.isAfter(DateTime(today.year, today.month, today.day))) {
      return 'Use a licence expiry date after the current demo day.';
    }
    return null;
  }

  void _clearFeedback(String _) {
    if (_error != null || _submitted) {
      setState(() {
        _error = null;
        _submitted = false;
      });
    }
  }

  @override
  void dispose() {
    _identity.dispose();
    _licence.dispose();
    _expiry.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (widget.state.accountId != widget.holder.id ||
        widget.state.role != widget.holder.role) {
      setState(
        () => _error = 'Sign in to your own staff profile to submit records.',
      );
      return;
    }
    final identity = _identity.text.trim();
    final driver = widget.holder.role == UserRole.driver;
    final error = identity.isEmpty
        ? 'Enter the submitted identity document reference.'
        : driver && _licence.text.trim().isEmpty
        ? 'Enter the driving licence reference.'
        : driver
        ? _expiryError(_expiry.text)
        : null;
    final validFields = _form.currentState?.validate() ?? false;
    if (error != null || !validFields) {
      setState(() {
        _error = error ?? 'Review the highlighted document fields.';
        _submitted = false;
      });
      return;
    }
    final result = await widget.state.submitStaffReview(
      widget.holder.id,
      identity: identity,
      licence: driver ? _licence.text.trim() : '',
      expiry: driver ? _parseDate(_expiry.text) : null,
    );
    if (!context.mounted) return;
    setState(() {
      _error = result;
      _submitted = result == null;
    });
    if (result == null) FocusManager.instance.primaryFocus?.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final holder = widget.holder;
    final driver = holder.role == UserRole.driver;
    final suspended = holder.status == 'Suspended';
    final canSubmit = holder.contactVerified && !suspended;
    final expiry = holder.licenceExpiry;
    final today = widget.state.today;
    final expired =
        driver &&
        expiry != null &&
        expiry.isBefore(DateTime(today.year, today.month, today.day));

    return Form(
      key: _form,
      child: AppPage(
        title: 'My documents',
        subtitle: 'Personal records for ${holder.name}',
        children: [
          const DemoPill(),
          const SizedBox(height: 16),
          Text(
            'Document references simulate local submissions. No file is uploaded or sent from this app.',
            style: TextStyle(color: p.muted),
          ),
          const SizedBox(height: 20),
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Current school record',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    StatusChip(holder.status),
                    if (expired) const StatusChip('Licence expired'),
                    if (!holder.contactVerified)
                      const StatusChip('Contact verification pending'),
                  ],
                ),
                const SizedBox(height: 16),
                _record(
                  context,
                  'Account',
                  '${holder.name} · ${holder.role.label}',
                ),
                _record(
                  context,
                  'Identity document',
                  holder.identityDocument.trim().isEmpty
                      ? 'Not submitted'
                      : holder.identityDocument,
                ),
                if (driver) ...[
                  _record(
                    context,
                    'Driving licence',
                    holder.licence.trim().isEmpty
                        ? 'Not submitted'
                        : holder.licence,
                  ),
                  _record(
                    context,
                    'Licence expiry',
                    expiry == null ? 'Not submitted' : shortDate(expiry),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          _notice(
            context,
            suspended
                ? 'Your staff profile is suspended. These records remain available, but a School Administrator must review the account before self-submission can resume.'
                : !holder.contactVerified
                ? 'Accept your school invitation and verify your contact before submitting personal documents.'
                : holder.status == 'Rejected'
                ? 'Your previous submission was rejected. You can revise these records and submit them for another school review. Contact your school for its decision details.'
                : 'Submitting new or renewed records changes your status to Submitted. Operational access remains unavailable until an authorised School Administrator independently verifies the records.',
            warning: !canSubmit || holder.status == 'Rejected',
          ),
          const SectionHeading('Submit personal records'),
          TextFormField(
            key: const ValueKey('staff-identity-input'),
            controller: _identity,
            enabled: canSubmit,
            onChanged: _clearFeedback,
            decoration: const InputDecoration(
              labelText: 'Identity document reference',
              helperText: 'Use a fictional reference for this local demo.',
              helperMaxLines: 3,
              errorMaxLines: 4,
              prefixIcon: Icon(Icons.badge_outlined),
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Enter the submitted identity document reference.'
                : null,
          ),
          if (driver) ...[
            const SizedBox(height: 18),
            TextFormField(
              key: const ValueKey('staff-licence-input'),
              controller: _licence,
              enabled: canSubmit,
              onChanged: _clearFeedback,
              decoration: const InputDecoration(
                labelText: 'Driving licence reference',
                errorMaxLines: 4,
                prefixIcon: Icon(Icons.drive_eta_outlined),
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Enter the driving licence reference.'
                  : null,
            ),
            const SizedBox(height: 18),
            TextFormField(
              key: const ValueKey('staff-licence-expiry-input'),
              controller: _expiry,
              enabled: canSubmit,
              keyboardType: TextInputType.datetime,
              onChanged: _clearFeedback,
              decoration: const InputDecoration(
                labelText: 'Licence expiry (YYYY-MM-DD)',
                helperText: 'Demo date format: year-month-day.',
                helperMaxLines: 3,
                errorMaxLines: 4,
                prefixIcon: Icon(Icons.event_outlined),
              ),
              validator: _expiryError,
            ),
          ],
          const SizedBox(height: 22),
          if (_error != null) ...[
            Semantics(
              liveRegion: true,
              child: Text(_error!, style: TextStyle(color: p.danger)),
            ),
            const SizedBox(height: 14),
          ],
          FilledButton.icon(
            key: const ValueKey('submit-own-staff-documents'),
            onPressed: canSubmit ? _submit : null,
            icon: const Icon(Icons.upload_file_outlined),
            label: Text(
              canSubmit ? 'Submit for school review' : 'Submission unavailable',
            ),
          ),
          if (_submitted) ...[
            const SizedBox(height: 18),
            Semantics(
              liveRegion: true,
              child: _notice(
                context,
                'Submission saved. Your school must verify the records before operational access is restored.',
              ),
            ),
          ],
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _record(BuildContext context, String title, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(color: AppPalette.of(context).muted, fontSize: 11),
        ),
        const SizedBox(height: 4),
        Text(value),
      ],
    ),
  );

  Widget _notice(BuildContext context, String message, {bool warning = false}) {
    final p = AppPalette.of(context);
    final color = warning ? p.warning : p.info;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: warning ? p.warningSurface : p.infoSurface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            warning ? Icons.info_outline : Icons.shield_outlined,
            color: color,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(message, style: TextStyle(color: color)),
          ),
        ],
      ),
    );
  }
}
