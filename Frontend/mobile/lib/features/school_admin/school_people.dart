part of 'school_admin_screen.dart';

class _AdminPeople extends StatefulWidget {
  const _AdminPeople({required this.state, this.staffOnly = false});
  final AppState state;
  final bool staffOnly;
  @override
  State<_AdminPeople> createState() => _AdminPeopleState();
}

class _AdminPeopleState extends State<_AdminPeople> {
  late int _type = widget.staffOnly ? 0 : 1;
  String _query = '';
  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          widget.staffOnly
              ? 'Your transport team'
              : 'Students & approved guardians',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 16),
        if (!widget.staffOnly)
          Wrap(
            spacing: 8,
            children: [
              for (final i in [1, 2])
                ChoiceChip(
                  label: Text(['Staff', 'Students', 'Guardians'][i]),
                  selected: _type == i,
                  onSelected: (_) => setState(() => _type = i),
                ),
            ],
          ),
        const SizedBox(height: 16),
        TextField(
          decoration: const InputDecoration(
            labelText: 'Search people',
            prefixIcon: Icon(Icons.search),
          ),
          onChanged: (v) async => setState(() => _query = v.toLowerCase()),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () async => openPage(
            context,
            _type == 0
                ? _StaffInvite(state: s)
                : _type == 1
                ? _StudentForm(state: s)
                : _GuardianInvite(state: s),
          ),
          icon: const Icon(Icons.person_add_outlined),
          label: Text(
            ['Invite staff', 'Register student', 'Invite guardian'][_type],
          ),
        ),
        const SizedBox(height: 18),
        if (_type == 0)
          for (final m in s.staff.where(
            (p) => '${p.name} ${p.role.label}'.toLowerCase().contains(_query),
          ))
            _tile(
              context,
              m.role.icon,
              m.name,
              '${m.role.label} · ${m.status}',
              _StaffReview(state: s, person: m),
            ),
        if (_type == 1)
          for (final c in s.children.where(
            (p) =>
                '${p.name} ${p.admissionNumber}'.toLowerCase().contains(_query),
          ))
            _tile(
              context,
              Icons.school_outlined,
              c.name,
              '${c.className} · ${s.route(c.routeId).code}',
              _StudentForm(state: s, child: c),
            ),
        if (_type == 2)
          for (final g in s.guardians.where(
            (p) => '${p.name} ${p.email}'.toLowerCase().contains(_query),
          ))
            _tile(
              context,
              Icons.family_restroom_outlined,
              g.name,
              '${g.approvedChildIds.length} approved links · ${g.contactVerified ? 'Contact verified' : 'Invitation pending'}',
              _GuardianDetail(state: s, guardian: g),
            ),
      ],
    );
  }
}

class _StaffInvite extends StatefulWidget {
  const _StaffInvite({required this.state});
  final AppState state;
  @override
  State<_StaffInvite> createState() => _StaffInviteState();
}

class _StaffInviteState extends State<_StaffInvite> {
  final name = TextEditingController(),
      email = TextEditingController(),
      phone = TextEditingController();
  UserRole role = UserRole.driver;
  @override
  void dispose() {
    name.dispose();
    email.dispose();
    phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _AdminPage(
    state: widget.state,
    title: 'Invite transport staff',
    builder: (context) => [
      const Text(
        'School-created accounts require contact verification, documents and a separate school review.',
      ),
      const SizedBox(height: 24),
      _field(name, 'Full name'),
      _field(email, 'Email', keyboard: TextInputType.emailAddress),
      _field(phone, 'Phone', keyboard: TextInputType.phone),
      DropdownButtonFormField<UserRole>(
        initialValue: role,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Staff role'),
        items: [
          for (final r in [
            UserRole.driver,
            UserRole.attendant,
            UserRole.fleetManager,
          ])
            DropdownMenuItem(value: r, child: Text(r.label)),
        ],
        onChanged: (v) async => setState(() => role = v!),
      ),
      const SizedBox(height: 24),
      FilledButton(
        onPressed: () async {
          final error = await widget.state.inviteStaff(
            name: name.text,
            email: email.text,
            phone: phone.text,
            staffRole: role,
          );
          if (!context.mounted) return;
          _result(context, error, success: 'Staff invitation created.');
          if (error == null) Navigator.pop(context);
        },
        child: const Text('Create demo invitation'),
      ),
    ],
  );
}

class _StaffReview extends StatelessWidget {
  const _StaffReview({required this.state, required this.person});
  final AppState state;
  final StaffMember person;
  @override
  Widget build(BuildContext context) => _AdminPage(
    state: state,
    title: 'Staff review',
    builder: (context) => [
      Text(person.name, style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 8),
      Text(person.role.label),
      const SizedBox(height: 12),
      StatusChip(person.status),
      _invitationReference(context, state, person.id),
      const SizedBox(height: 18),
      Text(
        'Identity: ${person.identityDocument.isEmpty ? 'Not submitted' : person.identityDocument}',
      ),
      const SizedBox(height: 12),
      if (person.role == UserRole.driver) ...[
        Text(
          'Licence: ${person.licence.isEmpty ? 'Not submitted' : person.licence}',
        ),
        const SizedBox(height: 8),
        Text(
          'Expiry: ${person.licenceExpiry == null ? 'Not submitted' : shortDate(person.licenceExpiry!)}',
        ),
      ],
      const SizedBox(height: 20),
      const Text(
        'A submitted document does not verify itself. Record a reason for every school review.',
      ),
      const SizedBox(height: 16),
      if (!state.serverMode)
        OutlinedButton(
          onPressed: () async {
            final expiry = person.role == UserRole.driver
                ? await showDatePicker(
                    context: context,
                    firstDate: state.today,
                    lastDate: DateTime(2035),
                    initialDate: DateTime(2028, 6, 30),
                  )
                : null;
            if (!context.mounted) return;
            if (person.role == UserRole.driver && expiry == null) return;
            _result(
              context,
              state.submitStaffReview(
                person.id,
                identity: 'Fictional submitted identity document',
                licence: 'DEMO-RENEWED-${person.id}',
                expiry: expiry,
              ),
              success:
                  'Local submission recorded; school verification still required.',
            );
          },
          child: const Text('Simulate submitted documents / renewal'),
        ),
      if (state.serverMode && person.status == 'Submitted')
        OutlinedButton(
          onPressed: () => _result(
            context,
            state.remoteCommand('staff.beginReview', {'id': person.id}),
          ),
          child: const Text('Begin document review'),
        ),
      const SizedBox(height: 12),
      FilledButton(
        onPressed: () async {
          final reason = await _ask(context, 'Approve staff verification');
          if (reason != null && context.mounted) {
            _result(
              context,
              state.reviewStaff(person.id, approve: true, reason: reason),
            );
          }
        },
        child: const Text('Verify and activate'),
      ),
      const SizedBox(height: 12),
      OutlinedButton(
        onPressed: () async {
          final reason = await _ask(context, 'Reject submission');
          if (reason != null && context.mounted) {
            _result(
              context,
              state.reviewStaff(person.id, approve: false, reason: reason),
            );
          }
        },
        child: const Text('Reject with reason'),
      ),
      const SizedBox(height: 12),
      TextButton(
        onPressed: () async {
          final reason = await _ask(context, 'Suspend operational access');
          if (reason != null && context.mounted) {
            _result(context, state.suspendStaff(person.id, reason));
          }
        },
        child: const Text('Suspend operational access'),
      ),
    ],
  );
}

class _StudentForm extends StatefulWidget {
  const _StudentForm({required this.state, this.child});
  final AppState state;
  final LinkedChild? child;
  @override
  State<_StudentForm> createState() => _StudentFormState();
}

class _StudentFormState extends State<_StudentForm> {
  late final name = TextEditingController(text: widget.child?.name),
      division = TextEditingController(text: widget.child?.className),
      admission = TextEditingController(text: widget.child?.admissionNumber);
  late String routeId = widget.child?.routeId ?? widget.state.routes.first.id,
      stop = widget.child?.stop ?? widget.state.routes.first.stops.first.name;
  @override
  void dispose() {
    name.dispose();
    division.dispose();
    admission.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _AdminPage(
    state: widget.state,
    title: widget.child == null ? 'Register student' : 'Student assignment',
    builder: (context) => [
      _field(name, 'Student name'),
      _field(division, 'Class / division'),
      _field(admission, 'Admission number'),
      DropdownButtonFormField<String>(
        initialValue: routeId,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Assigned route'),
        items: [
          for (final r in widget.state.routes)
            DropdownMenuItem(
              value: r.id,
              child: Text(r.name, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (v) async => setState(() {
          routeId = v!;
          stop = widget.state.route(routeId).stops.first.name;
        }),
      ),
      const SizedBox(height: 16),
      DropdownButtonFormField<String>(
        key: ValueKey('$routeId-$stop'),
        initialValue: stop,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Assigned stop'),
        items: [
          for (final p in widget.state.route(routeId).stops)
            DropdownMenuItem(
              value: p.name,
              child: Text(p.name, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (v) async => setState(() => stop = v!),
      ),
      const SizedBox(height: 24),
      FilledButton(
        onPressed: () async {
          final error = await widget.state.saveStudent(
            id: widget.child?.id,
            name: name.text,
            className: division.text,
            admission: admission.text,
            routeId: routeId,
            stop: stop,
          );
          if (!context.mounted) return;
          _result(context, error);
          if (error == null) Navigator.pop(context);
        },
        child: const Text('Save student assignment'),
      ),
      const SizedBox(height: 18),
      Text(
        'Guardian relationships are reviewed separately. Students cannot be added from a parent account.',
        style: TextStyle(color: AppPalette.of(context).muted),
      ),
    ],
  );
}

class _GuardianInvite extends StatefulWidget {
  const _GuardianInvite({required this.state});
  final AppState state;
  @override
  State<_GuardianInvite> createState() => _GuardianInviteState();
}

class _GuardianInviteState extends State<_GuardianInvite> {
  final name = TextEditingController(),
      email = TextEditingController(),
      phone = TextEditingController();
  late String child = widget.state.children.first.id;
  @override
  void dispose() {
    name.dispose();
    email.dispose();
    phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _AdminPage(
    state: widget.state,
    title: 'Invite parent / guardian',
    builder: (context) => [
      _field(name, 'Guardian name'),
      _field(email, 'Email', keyboard: TextInputType.emailAddress),
      _field(phone, 'Phone', keyboard: TextInputType.phone),
      DropdownButtonFormField<String>(
        initialValue: child,
        isExpanded: true,
        decoration: const InputDecoration(
          labelText: 'Student relationship to review',
        ),
        items: [
          for (final c in widget.state.children)
            DropdownMenuItem(value: c.id, child: Text(c.name)),
        ],
        onChanged: (v) async => setState(() => child = v!),
      ),
      const SizedBox(height: 24),
      FilledButton(
        onPressed: () async {
          final error = await widget.state.inviteGuardian(
            name: name.text,
            email: email.text,
            phone: phone.text,
            childId: child,
          );
          if (!context.mounted) return;
          _result(context, error);
          if (error == null) Navigator.pop(context);
        },
        child: const Text('Create demo invitation'),
      ),
    ],
  );
}

class _GuardianDetail extends StatelessWidget {
  const _GuardianDetail({required this.state, required this.guardian});
  final AppState state;
  final GuardianAccount guardian;
  @override
  Widget build(BuildContext context) => _AdminPage(
    state: state,
    title: 'Guardian relationships',
    builder: (context) => [
      Text(guardian.name, style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 8),
      Text(guardian.email),
      const SizedBox(height: 16),
      StatusChip(
        guardian.contactVerified ? 'Contact verified' : 'Invitation pending',
      ),
      if (!guardian.contactVerified)
        _invitationReference(context, state, guardian.id),
      if (!guardian.contactVerified && !state.serverMode)
        OutlinedButton(
          onPressed: () async => state.simulateGuardianAcceptance(guardian.id),
          child: const Text('Simulate invitation acceptance'),
        ),
      const SizedBox(height: 20),
      const Text(
        'Contact verification alone does not prove guardianship. Approve only the school-reviewed relationships.',
      ),
      const SizedBox(height: 12),
      for (final child in state.children)
        Card(
          child: SwitchListTile(
            title: Text(child.name),
            subtitle: Text(child.className),
            value: guardian.approvedChildIds.contains(child.id),
            onChanged: (v) async => _result(
              context,
              state.updateGuardianLink(guardian.id, child.id, approved: v),
            ),
          ),
        ),
    ],
  );
}
