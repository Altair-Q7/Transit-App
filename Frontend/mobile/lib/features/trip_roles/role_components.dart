part of 'role_screens.dart';

const _gold = AppColors.yellow;
const _ink = AppColors.ink;
AppPalette _palette(BuildContext context) => AppPalette.of(context);
Color _bg(BuildContext context) => _palette(context).background;

Color _toneSurface(BuildContext context, Color foreground) {
  final palette = _palette(context);
  if (foreground == palette.success) return palette.successSurface;
  if (foreground == palette.danger) return palette.dangerSurface;
  if (foreground == palette.warning) return palette.warningSurface;
  if (foreground == palette.info) return palette.infoSurface;
  // White/gold are used on the deliberately dark dashboard hero.
  return foreground.withValues(alpha: .12);
}

void _open(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
void _feedback(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), behavior: SnackBarBehavior.floating),
    );
String _time(DateTime t) =>
    '${t.hour % 12 == 0 ? 12 : t.hour % 12}:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'AM' : 'PM'}';
String _date(DateTime t) =>
    '${t.day} ${const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][t.month - 1]}';
bool _today(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

class _Panel extends StatelessWidget {
  const _Panel({
    required this.child,
    this.color,
    this.padding = const EdgeInsets.all(18),
  });
  final Widget child;
  final Color? color;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) => Material(
    color: color ?? _palette(context).surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(
        color: color == null
            ? _palette(context).border
            : color!.withValues(alpha: .2),
      ),
    ),
    child: Padding(padding: padding, child: child),
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.title, {this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 12),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: -.4,
            ),
          ),
        ),
        if (action != null)
          TextButton(
            onPressed: onAction,
            child: Text(action!, style: const TextStyle(fontSize: 12)),
          ),
      ],
    ),
  );
}

class _Chip extends StatelessWidget {
  const _Chip(this.label, {this.color});
  final String label;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final good = [
      'verified',
      'completed',
      'on schedule',
      'operational',
      'ready',
      'confirmed',
      'live',
      'active',
      'approved',
    ].any((v) => label.toLowerCase().contains(v));
    final bad = [
      'expired',
      'restricted',
      'interrupted',
      'cancelled',
      'offline',
      'breakdown',
      'inactive',
      'rejected',
      'suspended',
    ].any((v) => label.toLowerCase().contains(v));
    final pending = [
      'pending',
      'scheduled',
      'delay',
      'review',
      'not confirmed',
    ].any((v) => label.toLowerCase().contains(v));
    final tone =
        color ??
        (bad
            ? _palette(context).danger
            : pending
            ? _palette(context).warning
            : good
            ? _palette(context).success
            : _palette(context).info);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: _toneSurface(context, tone),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: tone,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, this.radius = 22, this.color = _gold});
  final String name;
  final double radius;
  final Color color;
  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: radius,
    backgroundColor: color == _gold
        ? _palette(context).warningSurface
        : _toneSurface(context, color),
    child: Text(
      name
          .split(' ')
          .where((e) => e.isNotEmpty)
          .take(2)
          .map((e) => e[0])
          .join(),
      style: TextStyle(
        color: color == _gold ? _palette(context).warning : color,
        fontSize: radius * .64,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
    this.color,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final Color? color;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: _Panel(
      padding: EdgeInsets.zero,
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 4),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: _toneSurface(context, color ?? _palette(context).success),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            icon,
            color: color ?? _palette(context).success,
            size: 22,
          ),
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
        ),
        subtitle: subtitle == null
            ? null
            : Text(
                subtitle!,
                style: TextStyle(
                  color: _palette(context).muted,
                  fontSize: 11,
                  height: 1.5,
                ),
              ),
        trailing: Icon(
          Icons.chevron_right_rounded,
          color: _palette(context).muted,
          size: 20,
        ),
        onTap: onTap,
      ),
    ),
  );
}

class _Info extends StatelessWidget {
  const _Info(
    this.message, {
    this.icon = Icons.info_outline_rounded,
    this.color,
  });
  final String message;
  final IconData icon;
  final Color? color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: _toneSurface(context, color ?? _palette(context).info),
      borderRadius: BorderRadius.circular(13),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 17, color: color ?? _palette(context).info),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            message,
            style: TextStyle(
              fontSize: 11,
              color: color ?? _palette(context).info,
              height: 1.6,
            ),
          ),
        ),
      ],
    ),
  );
}

class _RolePage extends StatelessWidget {
  const _RolePage({
    required this.state,
    required this.title,
    required this.builder,
  });
  final AppState state;
  final String title;
  final Widget Function() builder;
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: state,
    builder: (context, _) {
      final body = SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: builder(),
          ),
        ),
      );
      if (WorkspacePageScope.embeddedOf(context)) return body;
      return Scaffold(
        backgroundColor: _bg(context),
        appBar: AppBar(
          title: Text(
            title,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
          backgroundColor: _bg(context),
          surfaceTintColor: Colors.transparent,
        ),
        body: body,
      );
    },
  );
}

class _Empty extends StatelessWidget {
  const _Empty(
    this.title,
    this.message, {
    this.icon = Icons.event_available_rounded,
  });
  final String title, message;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 45, horizontal: 15),
    child: Column(
      children: [
        Icon(icon, color: _palette(context).muted, size: 45),
        const SizedBox(height: 15),
        Text(
          title,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 7),
        Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: _palette(context).muted,
            fontSize: 12,
            height: 1.6,
          ),
        ),
      ],
    ),
  );
}

class _Metric extends StatelessWidget {
  const _Metric(this.icon, this.value, this.label, {this.color});
  final IconData icon;
  final String value, label;
  final Color? color;
  @override
  Widget build(BuildContext context) => Expanded(
    child: _Panel(
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color ?? _palette(context).success, size: 23),
          const SizedBox(height: 12),
          Text(
            value,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: TextStyle(fontSize: 10, color: _palette(context).muted),
          ),
        ],
      ),
    ),
  );
}

class _StopTimeline extends StatelessWidget {
  const _StopTimeline({required this.route, this.selectedStop});
  final SchoolRoute route;
  final String? selectedStop;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < route.stops.length; i++)
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 28,
                child: Column(
                  children: [
                    Container(
                      width: 13,
                      height: 13,
                      margin: const EdgeInsets.only(top: 4),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: route.stops[i].name == selectedStop
                            ? _gold
                            : _palette(context).success,
                        border: Border.all(
                          color: _palette(context).surface,
                          width: 2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: _palette(
                              context,
                            ).success.withValues(alpha: .25),
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                    ),
                    if (i < route.stops.length - 1)
                      Expanded(
                        child: Container(
                          width: 2,
                          constraints: const BoxConstraints(minHeight: 30),
                          color: _palette(context).controlBorder,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        route.stops[i].name.toLowerCase().contains('school')
                            ? 'SCHOOL'
                            : route.stops[i].name == selectedStop
                            ? 'YOUR ASSIGNED STOP'
                            : 'STOP ${i + 1}',
                        style: TextStyle(
                          color: _palette(context).muted,
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          letterSpacing: .8,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        route.stops[i].name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Text(
                route.stops[i].time,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

class _TripCard extends StatelessWidget {
  const _TripCard({
    required this.state,
    required this.trip,
    required this.onTap,
  });
  final AppState state;
  final DemoTrip trip;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final route = state.routeForTrip(trip);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: _Panel(
        padding: EdgeInsets.zero,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(17),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: _gold.withValues(alpha: .16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        trip.startTime.hour < 12
                            ? Icons.wb_sunny_outlined
                            : Icons.wb_twilight_rounded,
                        color: _palette(context).warning,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            trip.title,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${route.code} · ${route.name}',
                            style: TextStyle(
                              color: _palette(context).muted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: _palette(context).muted,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      size: 14,
                      color: _palette(context).muted,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        '${_time(trip.startTime)} – ${_time(trip.endTime)}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    _Chip(trip.status.label),
                  ],
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Divider(height: 1),
                ),
                Row(
                  children: [
                    Icon(
                      Icons.directions_bus_outlined,
                      size: 14,
                      color: _palette(context).muted,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        state.vehicle(trip.vehicleId).registration,
                        style: TextStyle(
                          fontSize: 10,
                          color: _palette(context).muted,
                        ),
                      ),
                    ),
                    Text(
                      trip.recurring ? 'RECURRING' : trip.id,
                      style: TextStyle(
                        fontSize: 9,
                        color: _palette(context).muted,
                        letterSpacing: .7,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
