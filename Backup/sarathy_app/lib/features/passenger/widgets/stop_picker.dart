import 'package:flutter/material.dart';
import '../../../data/models.dart';
import '../../../shared/theme/app_theme.dart';

class StopPicker extends StatelessWidget {
  const StopPicker({
    super.key,
    required this.label,
    required this.stops,
    required this.value,
    required this.onChanged,
    this.icon = Icons.radio_button_checked_rounded,
  });
  final String label;
  final List<TransitStop> stops;
  final TransitStop? value;
  final ValueChanged<TransitStop> onChanged;
  final IconData icon;
  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(15),
    onTap: stops.isEmpty
        ? null
        : () async {
            final chosen = await _chooseStop(context, stops, label);
            if (chosen != null) onChanged(chosen);
          },
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 15),
      child: Row(
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary, size: 21),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label.toUpperCase(),
                  style: TextStyle(
                    fontSize: 9,
                    letterSpacing: 1.3,
                    fontWeight: FontWeight.w800,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  value?.name ?? 'Choose a stop',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: value == null
                        ? FontWeight.w400
                        : FontWeight.w700,
                    color: value == null
                        ? Theme.of(context).colorScheme.onSurfaceVariant
                        : Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.expand_more_rounded, size: 21),
        ],
      ),
    ),
  );
}

Future<TransitStop?> _chooseStop(
  BuildContext context,
  List<TransitStop> stops,
  String title,
) async {
  final search = TextEditingController();
  var query = '';
  final chosen = await showModalBottomSheet<TransitStop>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) {
        final filtered = stops
            .where(
              (s) => '${s.name} ${s.routeName}'.toLowerCase().contains(
                query.toLowerCase(),
              ),
            )
            .toList();
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: SizedBox(
              height: MediaQuery.sizeOf(context).height * .65,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: TextField(
                      controller: search,
                      decoration: const InputDecoration(
                        hintText: 'Find a stop',
                        prefixIcon: Icon(Icons.search_rounded),
                      ),
                      onChanged: (value) => setState(() => query = value),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: filtered.isEmpty
                        ? const Center(child: Text('No matching stops'))
                        : ListView.builder(
                            itemCount: filtered.length,
                            itemBuilder: (context, index) {
                              final stop = filtered[index];
                              return ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 24,
                                  vertical: 5,
                                ),
                                leading: const Icon(
                                  Icons.location_on_outlined,
                                  color: SarathyColors.teal,
                                ),
                                title: Text(stop.name),
                                subtitle: Text(
                                  stop.routeName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                onTap: () => Navigator.pop(context, stop),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
  search.dispose();
  return chosen;
}
