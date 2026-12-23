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

/// Weekly menu publisher (Menu()): pick a week, fill 3 bowls per day (non-veg / egg meal / veg) on the dog menu
/// and 2 (non-veg / egg meal) on the cat menu ("Menu for cats" switches between them), save as draft,
/// publish to the customer app or unpublish. The web planner is a 7×3 table; here each day is a card.
class AdminMenuScreen extends StatefulWidget {
  const AdminMenuScreen({super.key});
  @override
  State<AdminMenuScreen> createState() => _AdminMenuScreenState();
}

class _AdminMenuScreenState extends State<AdminMenuScreen> {
  String _week = weekKey();
  /// 'dog' or 'cat': which of the week's two menus is being edited. Both are saved and published together.
  String _species = 'dog';
  final Map<String, MenuDraft> _drafts = {'dog': emptyDraft('dog'), 'cat': emptyDraft('cat')};
  final Map<String, String> _notes = {'dog': '', 'cat': ''};
  MenuDraft get _draft => _drafts[_species]!;
  set _draft(MenuDraft d) => _drafts[_species] = d;
  bool get _isCat => _species == 'cat';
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
    for (final sp in const ['dog', 'cat']) {
      _drafts[sp] = draftOf(m, sp);
      _notes[sp] = m?.noteFor(sp) ?? '';
    }
    final note = _notes[_species]!;
    // Not during build: the text field listens to the controller.
    if (_note.text != note) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_dirty) _note.text = note;
      });
    }
    _draftWeek = _week;
    _dirty = false;
  }

  /// "Menu for cats" / "Menu for dogs".
  void _switchSpecies() => setState(() {
        _species = _isCat ? 'dog' : 'cat';
        _note.text = _notes[_species]!;
      });

  Map<String, Object?> _payload() => menuPayload(_drafts['dog']!, _notes['dog']!, _drafts['cat']!, _notes['cat']!);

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

  Future<void> _save() => _run(() => AppScope.admin(context).saveMenu(_week, _payload()), 'Menu saved');

  Future<void> _publish() async {
    if (!(draftComplete(_drafts['dog']!, 'dog') && draftComplete(_drafts['cat']!, 'cat')) &&
        !await confirmDialog(context, 'Some sections are empty. Customers will see fewer dishes on those days. Publish anyway?', yes: 'Publish')) {
      return;
    }
    if (!mounted) return;
    await _run(() => AppScope.admin(context).saveMenu(_week, _payload(), publish: true),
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
    if (_isCat && !prev.hasCatMenu) return toast(context, 'No cat menu in the previous week');
    _edit(() => _draft = draftOf(prev, _species));
    toast(context, 'Copied last week — tweak a few dishes so it feels fresh');
  }

  void _shuffle(Snapshot db) {
    final d = rotationDraft(db.recipes, _week, _species);
    if (d == null) return toast(context, _isCat ? 'Add non-veg and egg recipes for cats first' : 'Add non-veg, egg and veg recipes first');
    _edit(() => _draft = d);
    toast(context, 'Filled with a rotation of available recipes');
  }

  Future<void> _clear() async {
    if (!await confirmDialog(context, 'Clear all ${_isCat ? 'cat' : 'dog'} bowls for this week?', yes: 'Clear')) return;
    _edit(() => _draft = emptyDraft(_species));
  }

  Future<void> _pickDish(Snapshot db, String day, MenuSection s) async {
    final recipes = db.recipes.where((r) => r.course == 'meal' && r.diet == s.id && forSpecies(r, _species)).toList();
    final current = _draft[day]![s.id];
    // '' = clear the section
    final picked = await showFpSheet<String>(context, (c, _) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('${kDayNames[day]} · ${s.emoji} ${s.label}', style: FP.display(20)),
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
            subtitle: Text('${money(r.price)} / ${money(portionPrice(r, '500 g'))}${r.kcal > 0 ? ' · ${r.kcal} kcal' : ''}${r.available ? '' : ' · unavailable'}'),
            trailing: r.id == current ? const Icon(Icons.check_circle, color: FP.pine) : null,
            onTap: () => Navigator.pop(c, r.id),
          ),
        if (recipes.isEmpty) const Padding(padding: EdgeInsets.all(12), child: Text('No recipes for this section yet.', style: FP.small)),
      ]);
    });
    if (picked == null || !mounted) return;
    final v = picked.isEmpty ? null : picked;
    if (v == current) return;
    _edit(() => _draft[day]![s.id] = v);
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
                  Eyebrow('$_week${isCur ? ' · this week' : past ? ' · past' : ''} · ${_isCat ? '🐱 Menu for cats' : '🐶 Menu for dogs'}'),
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
              Text('${filledSlots(_draft)}/${menuSize(_species)} ${_isCat ? 'cat' : 'dog'} bowls filled', style: FP.small),
            ]),
            const SizedBox(height: 14),
            if (past)
              Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                const Text('Past weeks are read-only.', style: FP.small),
                FpChip(_isCat ? '🐶 Menu for dogs' : '🐱 Menu for cats', onTap: _switchSpecies),
              ])
            else ...[
              Wrap(spacing: 8, runSpacing: 8, children: [
                FpChip('⧉ Copy previous week', onTap: _busy ? null : () => _copyPrev(db)),
                FpChip('🔀 Auto-fill & rotate', onTap: _busy ? null : () => _shuffle(db)),
                FpChip('Clear', onTap: _busy ? null : _clear),
                FpChip(_isCat ? '🐶 Menu for dogs' : '🐱 Menu for cats', onTap: _busy ? null : _switchSpecies),
              ]),
              if (_isCat) ...[
                const SizedBox(height: 10),
                const Text('🐱 $kCatMenuInfo Publishing publishes the dog and cat menus for this week together.', style: FP.small),
              ],
              const SizedBox(height: 14),
              TextField(
                controller: _note,
                maxLength: 200,
                onChanged: (v) => setState(() {
                  _notes[_species] = v;
                  _dirty = true;
                }),
                decoration: InputDecoration(
                  labelText: 'Announcement on the customer ${_isCat ? 'cat' : 'dog'} menu (optional)',
                  hintText: _isCat ? 'e.g. Warm, fresh and homemade bowls for cats ❄️' : 'e.g. Winter Special — warm, homemade bowls ❄️',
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
            sections: sectionsFor(_species),
            recipe: db.recipe,
            readOnly: past || _busy,
            onPick: (s) => _pickDish(db, day, s),
          ),
          const SizedBox(height: 10),
        ],
        Text(
            _isCat
                ? 'Tip: cat bowls are high-protein with very little grain. Only recipes marked for cats in the Recipe library are listed.'
                : 'Tip: non-veg bowls follow the 50/25/20/5 protein–carb–veg–fat split; veg bowls 30/30/30/10. Each section lists the recipes with that diet.',
            style: FP.tiny),
      ]),
    );
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({required this.day, required this.date, required this.today, required this.draft, required this.sections, required this.recipe, required this.readOnly, required this.onPick});
  final List<MenuSection> sections;
  final String day;
  final DateTime date;
  final bool today, readOnly;
  final Map<String, String?> draft;
  final Recipe? Function(String id) recipe;
  final void Function(MenuSection section) onPick;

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
          for (final s in sections)
            Builder(builder: (_) {
              final id = draft[s.id];
              final r = id == null ? null : recipe(id);
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: readOnly ? null : () => onPick(s),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(children: [
                    if (r != null) FoodArt(r, size: 40) else const _EmptyArt(),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${s.emoji} ${s.label}', style: FP.tiny.copyWith(fontWeight: FontWeight.w800)),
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
