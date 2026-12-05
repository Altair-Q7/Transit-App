part of 'app_state.dart';

extension LocalInvitations on AppState {
  String _emailKey(String value) => value.trim().toLowerCase();

  String _phoneKey(String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 14 && digits.startsWith('0091')) {
      return digits.substring(4);
    }
    if (digits.length == 12 && digits.startsWith('91')) {
      return digits.substring(2);
    }
    return digits;
  }

  String? contactConflict({
    required String email,
    String phone = '',
    String? exceptId,
  }) {
    final key = _emailKey(email), phoneKey = _phoneKey(phone);
    final contacts = <(String, String, String)>[
      ('platform-1', 'platform@sarathy.demo', '9000000000'),
      for (final person in staff)
        (person.id, staffEmails[person.id] ?? '', person.phone),
      for (final guardian in guardians)
        (guardian.id, guardian.email, guardian.phone),
      for (final admin in schoolAdministrators)
        (admin.id, admin.email, admin.id == 'admin-1' ? '9000000001' : ''),
    ];
    if (contacts.any(
      (c) =>
          c.$1 != exceptId &&
          ((key.isNotEmpty && _emailKey(c.$2) == key) ||
              (phoneKey.isNotEmpty && _phoneKey(c.$3) == phoneKey)),
    )) {
      return 'This email or phone already belongs to a demo account; use its existing school relationship.';
    }
    return null;
  }

  String? accountEmail(String id) =>
      staffEmails[id] ??
      guardians.where((g) => g.id == id).firstOrNull?.email ??
      schoolAdministrators.where((a) => a.id == id).firstOrNull?.email;

  UserRole? accountRole(String id) =>
      staff.where((s) => s.id == id).firstOrNull?.role ??
      (guardians.any((g) => g.id == id)
          ? UserRole.parent
          : schoolAdministrators.any((a) => a.id == id)
          ? UserRole.schoolAdmin
          : null);

  bool matchesAccountContact(String id, String contact) {
    if (contact.contains('@')) {
      return _emailKey(accountEmail(id) ?? '') == _emailKey(contact);
    }
    final phone =
        staff.where((s) => s.id == id).firstOrNull?.phone ??
        guardians.where((g) => g.id == id).firstOrNull?.phone ??
        (id == 'admin-1' ? '9000000001' : '');
    return _phoneKey(contact).isNotEmpty &&
        _phoneKey(phone) == _phoneKey(contact);
  }

  DemoInvitation? invitationFor(String id) => _invitations[id];

  void _issueInvitation(String id, String email) {
    _invitations[id] = DemoInvitation(
      accountId: id,
      email: _emailKey(email),
      code: 'SC-INV-${(++_invitationSequence).toString().padLeft(6, '0')}',
      expiresAt: today.add(const Duration(hours: 48)),
    );
  }

  DemoInvitation? matchingInvitation(String code, String contact) =>
      _invitations.values
          .where(
            (i) =>
                !i.accepted &&
                i.expiresAt.isAfter(today) &&
                i.code == code.trim().toUpperCase() &&
                matchesAccountContact(i.accountId, contact),
          )
          .firstOrNull;

  String? acceptInvitation({
    required String code,
    required String contact,
    required String otp,
    required String password,
  }) {
    final invitation = matchingInvitation(code, contact);
    if (invitation == null) {
      return 'This invitation does not match the invited contact, has expired or was already used.';
    }
    if (otp != '246810') {
      return 'Enter the local demo verification code 246810.';
    }
    if (password.length < 8 ||
        !RegExp(r'[0-9]').hasMatch(password) ||
        !RegExp(r'[^a-zA-Z0-9]').hasMatch(password)) {
      return 'Use at least 8 characters, a number and a special character.';
    }
    _passwords[invitation.accountId] = password;
    _markContactAccepted(invitation.accountId);
    _audit(
      'Local invitation accepted',
      '${invitation.accountId} · contact and password set; school approval remains separate',
    );
    _changed();
    return null;
  }

  void _markContactAccepted(String id) {
    final person = staff.where((s) => s.id == id).firstOrNull;
    final guardian = guardians.where((g) => g.id == id).firstOrNull;
    final admin = schoolAdministrators.where((a) => a.id == id).firstOrNull;
    if (person != null) person.contactVerified = true;
    if (guardian != null) guardian.contactVerified = true;
    if (admin != null) admin.contactVerified = true;
    _invitations[id]?.accepted = true;
  }
}
