import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../common/widgets.dart';
import '../../core/constants.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../routing/app_scope.dart';
import '../customer_app.dart';
import '../widgets.dart';

/// Refer & earn (#/refer): code, share / copy, progress paws, how it works, friends list.
class ReferScreen extends StatelessWidget {
  const ReferScreen({super.key});

  /// Same invite link as the web app: {server}/customer/?ref=CODE.
  static String shareLink(BuildContext context, String code) => '${AppScope.read(context).server}/customer/?ref=$code';

  static Future<void> copy(BuildContext context, String v) async {
    await Clipboard.setData(ClipboardData(text: v));
    if (context.mounted) toast(context, 'Copied ✓');
  }

  @override
  Widget build(BuildContext context) {
    final db = AppScope.of(context).db;
    final r = db.referral;
    final link = shareLink(context, r.code);
    final msg = 'My pet loves FoodPeto — fresh home-cooked meals for dogs & cats 🐾 Sign up with my code ${r.code} and order your first bowl: $link';
    final friends = [...r.friends]..sort((a, b) => b.joined.compareTo(a.joined));
    return ListView(padding: EdgeInsets.zero, children: [
      GreenHeader(
        back: 'Home',
        onBack: () => CustomerShell.tab.value = CustomerTab.home,
        eyebrow: 'Refer & earn',
        title: 'Invite ${r.per} friends,\nget 1 meal free 🎁',
        subtitle: 'Every ${r.per} friends who sign up with your code and get their first order delivered = one free bowl for your pet.',
      ),
      CSection(
        child: Column(children: [
          if (r.available > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(color: FP.mustardSoft, borderRadius: BorderRadius.circular(99), border: Border.all(color: FP.mustard)),
              child: Text('🎁 ${r.available} free meal${r.available > 1 ? 's' : ''} ready to use', style: const TextStyle(color: FP.mustardDeep, fontWeight: FontWeight.w900)),
            ),
          const Eyebrow('Progress to your next free meal'),
          const SizedBox(height: 12),
          PawProgress(n: r.towardNext, per: r.per, big: true),
          const SizedBox(height: 10),
          Text('${r.towardNext} of ${r.per} friends', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
          Text('${r.per - r.towardNext} more to go${r.pending > 0 ? ' · ${r.pending} friend${r.pending > 1 ? 's' : ''} joined but haven\'t ordered yet' : ''}', textAlign: TextAlign.center, style: FP.small),
        ]),
      ),
      CSection(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('YOUR CODE', style: TextStyle(fontWeight: FontWeight.w800, color: FP.inkSoft, fontSize: 12.5)),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
            decoration: BoxDecoration(color: FP.creamSoft, borderRadius: BorderRadius.circular(14), border: Border.all(color: FP.line, width: 1.5)),
            child: Row(children: [
              Expanded(child: Text(r.code, style: FP.display(24, color: FP.pine).copyWith(letterSpacing: 2))),
              OutlinedButton(onPressed: () => copy(context, r.code), child: const Text('Copy')),
            ]),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: FP.whatsapp, minimumSize: const Size.fromHeight(48)),
            onPressed: () => launchUrl(Uri.parse('https://wa.me/?text=${Uri.encodeComponent(msg)}'), mode: LaunchMode.externalApplication),
            icon: const Icon(Icons.chat_outlined),
            label: const Text('Share on WhatsApp'),
          ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: () => SharePlus.instance.share(ShareParams(text: msg, subject: 'FoodPeto')), child: const Text('Share…'))),
            const SizedBox(width: 8),
            Expanded(child: OutlinedButton(onPressed: () => copy(context, link), child: const Text('Copy invite link'))),
          ]),
        ]),
      ),
      CSection(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('How it works', style: FP.bold),
          for (final (n, t, s) in [
            ('1', 'Share your code', 'Send it to friends with dogs or cats.'),
            ('2', 'They sign up & order', 'A friend counts once their first order is delivered.'),
            ('3', 'Every ${r.per} friends = 1 free meal', 'Switch it on at checkout. Covers one meal bowl, up to ${money(db.settings.freeMealCap == 0 ? 300 : db.settings.freeMealCap)}.'),
          ])
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Avatar(n, size: 28, bg: FP.sage, fg: FP.pine),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: FP.bold), Text(s, style: FP.small)])),
              ]),
            ),
        ]),
      ),
      CSection(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Text('Your friends', style: FP.bold),
            const Spacer(),
            Flexible(child: Text('${r.qualified} ordered · ${r.earned} meal${r.earned == 1 ? '' : 's'} earned · ${r.used} used', textAlign: TextAlign.right, style: FP.small)),
          ]),
          if (friends.isEmpty)
            const Padding(padding: EdgeInsets.all(20), child: Center(child: Text('No friends yet — share your code to get started.', style: FP.small)))
          else
            for (final f in friends)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Row(children: [
                  Avatar(initial(f.name), size: 36, bg: FP.sage, fg: FP.pine),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(f.name, style: FP.bold), Text('Joined ${fmtDate(f.joined)}', style: FP.tiny)])),
                  f.qualified ? const FpBadge('✓ Ordered') : const FpBadge('Joined · no order yet', tone: Tone.mustard),
                ]),
              ),
        ]),
      ),
      const SignOff('More friends, more free bowls. 🐾'),
    ]);
  }
}
