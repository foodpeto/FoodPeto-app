import 'package:flutter/material.dart';

import '../../common/widgets.dart';
import '../../core/constants.dart';
import '../../core/format.dart';
import '../../core/logic.dart';
import '../../core/theme.dart';
import '../../models/catalog.dart';
import '../../models/snapshot.dart';
import '../../routing/app_scope.dart';
import '../admin_logic.dart';

/// Weekly menu publisher (Menu()): pick a week, fill 4 dishes per day (morning / evening × non-veg / veg),
/// save as draft, publish to the customer app or unpublish. The web planner is a 7×4 table; here each day is a card.
class AdminMenuScreen extends StatefulWidget {
  const AdminMenuScreen({super.key});
  @override
  State<AdminMenuScreen> createState() => _AdminMenuScreenState();
}

const _cols = [
  ('morning', 'nonveg', '☀️ Morning · Non-veg'),
  ('morning', 'veg', '☀️ Morning · Veg'),
  ('evening', 'nonveg', '🌙 Evening · Non-veg'),
  ('evening', 'veg', '🌙 Evening · Veg'),
];

class _AdminMenuScreenState extends State<AdminMenuScreen> {
  String _week = weekKey();
  MenuDraft _draft = emptyDraft();
  String? _draftWeek;
  bool _dirty = false;
  bool _busy = false;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  /// Load the server copy into the draft when the week changes, or whenever there are no unsaved edits
  /// (so a menu changed on another device shows up here).
  void _sync(Snapshot db) {
    if (_draftWeek == _week && _dirty) return;
    final m = db.menus[_week];
    _draft = draftOf(m);
    final note = m?.note ?? '';
    // Not during build: the text field listens to the controller.
    if (_note.text != note) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_dirty) _note.text = note;
      });
    }
    _draftWeek = _week;
    _dirty = false;
  }

  void _edit(VoidCallback fn) => setState(() {
        fn();
        _dirty = true;
      });

  Future<void> _goWeek(int d) async {
    if (_dirty && !await confirmDialog(context, 'Discard unsaved menu changes?', yes: 'Discard')) return;
    setState(() {
      _week = d == 0 ? weekKey() : addWeeks(_week, d);
      _draftWeek = null;
      _dirty = false;
    });
  }

  Future<void> _run(Future<void> Function() fn, String done) async {
    setState(() => _busy = true);
    final ok = await runAction(context, () async {
      await fn();
      return true;
    });
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (ok == true) {
        _dirty = false;
        _draftWeek = null; // reload what the server saved
      }
    });
    if (ok == true) toast(context, done, ms: 3000);
  }

  Future<void> _save() => _run(() => AppScope.admin(context).saveMenu(_week, menuPayload(_draft, _note.text)), 'Menu saved');

  Future<void> _publish() async {
    if (!draftComplete(_draft) &&
        !await confirmDialog(context, 'Some slots are empty. Customers will see fewer dishes on those days. Publish anyway?', yes: 'Publish')) {
      return;
    }
    if (!mounted) return;
    await _run(() => AppScope.admin(context).saveMenu(_week, menuPayload(_draft, _note.text), publish: true),
        '🚀 Menu for ${weekLabel(_week)} is live in the customer app');
  }

  Future<void> _unpublish() async {
    if (!await confirmDialog(context, "Unpublish? Customers will no longer see or order from this week's menu.", yes: 'Unpublish')) return;
    if (!mounted) return;
    await _run(() => AppScope.admin(context).unpublishMenu(_week), 'Menu moved back to draft');
  }

  void _copyPrev(Snapshot db) {
    final prev = db.menus[addWeeks(_week, -1)];
    if (prev == null) return toast(context, 'No menu for the previous week');
    _edit(() => _draft = draftOf(prev));
    toast(context, 'Copied last week — tweak a few dishes so it feels fresh');
  }

  void _shuffle(Snapshot db) {
    final d = rotationDraft(db.recipes, _week);
    if (d == null) return toast(context, 'Add veg and non-veg recipes first');
    _edit(() => _draft = d);
    toast(context, 'Filled with a rotation of available recipes');
  }

  Future<void> _clear() async {
    if (!await confirmDialog(context, 'Clear all slots for this week?', yes: 'Clear')) return;
    _edit(() => _draft = emptyDraft());
  }

  Future<void> _pickDish(Snapshot db, String day, String slot, String col, String label) async {
    final recipes = db.recipes.where((r) => r.course == 'meal' && fitsSlot(r, col)).toList();
    final current = _draft[day]![slot]![col];
    // '' = clear the slot
    final picked = await showFpSheet<String>(context, (c, _) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('${kDayNames[day]} · $label', style: FP.display(20)),
        const SizedBox(height: 8),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const _EmptyArt(),
          title: const Text('— Choose dish —', style: TextStyle(color: FP.inkSoft, fontWeight: FontWeight.w700)),
          trailing: current == null ? const Icon(Icons.check_circle, color: FP.pine) : null,
          onTap: () => Navigator.pop(c, ''),
        ),
        for (final r in recipes)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: FoodArt(r, size: 40),
            title: Row(children: [VMark(r.diet), const SizedBox(width: 6), Expanded(child: Text(r.name, style: const TextStyle(fontWeight: FontWeight.w800)))]),
            subtitle: Text('${money(r.price)} · ${r.kcal} kcal${r.available ? '' : ' · unavailable'}'),
            trailing: r.id == current ? const Icon(Icons.check_circle, color: FP.pine) : null,
            onTap: () => Navigator.pop(c, r.id),
          ),
        if (recipes.isEmpty) const Padding(padding: EdgeInsets.all(12), child: Text('No recipes for this slot yet.', style: FP.small)),
      ]);
    });
    if (picked == null || !mounted) return;
    final v = picked.isEmpty ? null : picked;
    if (v == current) return;
    _edit(() => _draft[day]![slot]![col] = v);
  }

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context);
    final db = repo.db;
    _sync(db);
    final m = db.menus[_week];
    final isCur = _week == weekKey();
    final past = isPastWeek(_week);
    final st = m == null ? 'none' : m.status;
    final today = DateTime.now();

    return RefreshIndicator(
      onRefresh: () => repo.refresh().catchError((_) {}),
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 30), children: [
        FpCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              _RoundIcon(icon: Icons.chevron_left, tooltip: 'Previous week', onTap: () => _goWeek(-1)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Eyebrow('$_week${isCur ? ' · this week' : past ? ' · past' : ''}'),
                  Text(weekLabel(_week), maxLines: 1, overflow: TextOverflow.ellipsis, style: FP.display(19)),
                ]),
              ),
              if (!isCur) TextButton(onPressed: () => _goWeek(0), child: const Text('Today')),
              _RoundIcon(icon: Icons.chevron_right, tooltip: 'Next week', onTap: () => _goWeek(1)),
            ]),
            const SizedBox(height: 12),
            Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              _StatusPill(status: st, publishedAt: m?.publishedAt),
              if (_dirty) const Text('● Unsaved changes', style: TextStyle(color: FP.mustardDeep, fontWeight: FontWeight.w800, fontSize: 13)),
              Text('${filledSlots(_draft)}/28 slots filled', style: FP.small),
            ]),
            const SizedBox(height: 14),
            if (past)
              const Text('Past weeks are read-only.', style: FP.small)
            else ...[
              Wrap(spacing: 8, runSpacing: 8, children: [
                FpChip('⧉ Copy previous week', onTap: _busy ? null : () => _copyPrev(db)),
                FpChip('🔀 Auto-fill & rotate', onTap: _busy ? null : () => _shuffle(db)),
                FpChip('Clear', onTap: _busy ? null : _clear),
              ]),
              const SizedBox(height: 14),
              TextField(
                controller: _note,
                maxLength: 200,
                onChanged: (_) => setState(() => _dirty = true),
                decoration: const InputDecoration(
                  labelText: 'Announcement on the customer menu (optional)',
                  hintText: 'e.g. Diwali week special — extra paneer & pumpkin bowls 🪔',
                  counterText: '',
                ),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: _busy || (st == 'published' && !_dirty) ? null : _publish,
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                child: Text(st == 'published' ? 'Publish changes' : '🚀 Publish to customers'),
              ),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: OutlinedButton(onPressed: _busy || !_dirty ? null : _save, child: Text('Save ${st == 'published' ? 'changes' : 'draft'}'))),
                if (st == 'published') ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(foregroundColor: FP.danger, side: const BorderSide(color: FP.danger, width: 1.5)),
                      onPressed: _busy ? null : _unpublish,
                      child: const Text('Unpublish'),
                    ),
                  ),
                ],
              ]),
            ],
          ]),
        ),
        const SizedBox(height: 14),
        for (final day in kDays) ...[
          _DayCard(
            day: day,
            date: dateOf(_week, day),
            today: sameDay(dateOf(_week, day), today),
            draft: _draft[day]!,
            recipe: db.recipe,
            readOnly: past || _busy,
            onPick: (slot, col, label) => _pickDish(db, day, slot, col, label),
          ),
          const SizedBox(height: 10),
        ],
        const Text('Tip: non-veg bowls follow the 50/25/20/5 protein–carb–veg–fat split; veg bowls 30/30/30/10. Egg bowls appear under veg with an amber marker.',
            style: FP.tiny),
      ]),
    );
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({required this.day, required this.date, required this.today, required this.draft, required this.recipe, required this.readOnly, required this.onPick});
  final String day;
  final DateTime date;
  final bool today, readOnly;
  final Map<String, Map<String, String?>> draft;
  final Recipe? Function(String id) recipe;
  final void Function(String slot, String col, String label) onPick;

  @override
  Widget build(BuildContext context) => FpCard(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
        border: today ? const BorderSide(color: FP.mustard, width: 1.5) : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text(kDayNames[day]!, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            const SizedBox(width: 8),
            Text(fmtDate(date), style: FP.small),
            const Spacer(),
            if (today) const FpBadge('Today', tone: Tone.mustard),
          ]),
          const SizedBox(height: 6),
          for (final (slot, col, label) in _cols)
            Builder(builder: (_) {
              final id = draft[slot]![col];
              final r = id == null ? null : recipe(id);
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: readOnly ? null : () => onPick(slot, col, label),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(children: [
                    if (r != null) FoodArt(r, size: 40) else const _EmptyArt(),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(label, style: FP.tiny.copyWith(fontWeight: FontWeight.w800)),
                        Text(
                          r == null ? '— Choose dish —' : '${r.name}${r.available ? '' : ' (unavailable)'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: r == null ? FP.inkFaint : FP.ink),
                        ),
                      ]),
                    ),
                    if (!readOnly) const Icon(Icons.expand_more, color: FP.inkFaint),
                  ]),
                ),
              );
            }),
        ]),
      );
}

/// Dashed placeholder for an empty slot.
class _EmptyArt extends StatelessWidget {
  const _EmptyArt();
  @override
  Widget build(BuildContext context) => Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(color: FP.creamSoft, borderRadius: BorderRadius.circular(12), border: Border.all(color: FP.line, width: 1.5)),
      );
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({required this.icon, required this.tooltip, required this.onTap});
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: tooltip,
        onPressed: onTap,
        style: IconButton.styleFrom(backgroundColor: Colors.white, side: const BorderSide(color: FP.line, width: 1.5)),
        icon: Icon(icon, color: FP.ink),
      );
}

/// Published / Draft / Not created (.status-pill).
class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status, this.publishedAt});
  final String status;
  final int? publishedAt;
  @override
  Widget build(BuildContext context) {
    final (bg, fg, text) = switch (status) {
      'published' => (FP.sage, FP.pine, 'Published${publishedAt != null ? ' ${fmtDay(publishedAt!)}' : ''}'),
      'draft' => (FP.mustardSoft, FP.mustardDeep, 'Draft'),
      _ => (FP.creamSoft, FP.inkFaint, 'Not created'),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99), border: status == 'none' ? Border.all(color: FP.line) : null),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: fg, shape: BoxShape.circle)),
        const SizedBox(width: 8),
        Text(text, style: TextStyle(color: fg, fontWeight: FontWeight.w900, fontSize: 13)),
      ]),
    );
  }
}
