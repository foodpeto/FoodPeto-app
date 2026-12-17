import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../common/auth/change_password.dart';
import '../../common/auth/delete_account.dart';
import '../../common/widgets.dart';
import '../../core/theme.dart';
import '../../routing/app_scope.dart';
import '../customer_app.dart';
import '../customer_controller.dart';
import '../sheets/address_sheet.dart';
import '../widgets.dart';
import 'pet_form.dart';
import 'services_screen.dart';

/// Account (#/profile): pets, refer, vets, addresses, orders, plans, support, password, log out, version & update check.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context);
    final db = repo.db;
    final me = db.customers.first;
    final r = db.referral;
    final phone = db.settings.phone;
    final updates = AppScope.updatesOf(context);

    Widget row(Widget lead, String title, String? sub, VoidCallback onTap, {bool chevron = true}) => InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 13),
            child: Row(children: [
              SizedBox(width: 30, child: Center(child: lead)),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: FP.bold), if (sub != null) Text(sub, style: FP.small)])),
              if (chevron) const Icon(Icons.chevron_right, color: FP.inkFaint),
            ]),
          ),
        );
    Widget emoji(String e) => Text(e, style: const TextStyle(fontSize: 20));

    return ListView(padding: EdgeInsets.zero, children: [
      GreenHeader(
        child: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(children: [
            Avatar(initial(me.name), size: 56, bg: FP.creamSoft, fg: FP.pine, fontSize: 24),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(me.name, style: FP.display(24, color: FP.creamSoft)),
                Text(me.email, style: TextStyle(fontSize: 13, color: FP.creamSoft.withValues(alpha: .85))),
                Text('+91 ${me.phone}', style: TextStyle(fontSize: 13, color: FP.creamSoft.withValues(alpha: .85))),
              ]),
            ),
          ]),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
        child: Column(children: [
          SectionHeader(title: 'My pets', action: '+ Add pet', onAction: () => showPetSheet(context, null)),
          for (final p in me.pets)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: FpCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                onTap: () => showPetSheet(context, p),
                child: Row(children: [
                  Avatar(p.emoji, bg: FP.sage, fontSize: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(p.name, style: FP.bold),
                      Text('${p.breed} · ${p.ageY}y ${p.ageM}m · ${p.weight == null ? '?' : (p.weight! == p.weight!.roundToDouble() ? p.weight!.round() : p.weight)} kg · ${p.diet == 'veg' ? 'Veg' : p.diet == 'custom' ? 'Customised' : 'Non-veg'}', style: FP.small),
                      if (p.allergies.isNotEmpty) Text('Allergic to ${p.allergies.join(', ')}', style: const TextStyle(color: FP.danger, fontWeight: FontWeight.w800, fontSize: 11.5)),
                    ]),
                  ),
                  const Icon(Icons.edit_outlined, color: FP.inkFaint, size: 20),
                ]),
              ),
            ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: FpCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(children: [
            row(emoji('🎁'), 'Refer & earn', 'Code ${r.code} · ${r.available} free meal${r.available == 1 ? '' : 's'} available', () => CustomerShell.tab.value = CustomerTab.refer),
            row(emoji('🩺'), 'Vet care', 'Partner vets · member discounts', () => openVets(context)),
            row(emoji('🦮'), 'Pet trainers', 'Obedience & behaviour · member discounts', () => openServices(context, ServiceKind.trainer)),
            row(emoji('🆘'), 'Pet helpline', 'Lost & found pets · rescue contacts', () => openHelpline(context)),
            row(emoji('✂️'), 'Pet groomers', 'Bath, haircut & spa · member discounts', () => openServices(context, ServiceKind.groomer)),
            row(const Icon(Icons.location_on_outlined), 'Addresses', '${me.addresses.length} saved', () => showAddressSheet(context)),
            row(const Icon(Icons.receipt_long_outlined), 'Your orders', '${db.orders.length} orders', () => CustomerShell.tab.value = CustomerTab.orders),
            row(const Icon(Icons.calendar_month_outlined), 'Meal plans', 'Manage subscriptions', () => openPlans(context)),
            row(const Icon(Icons.chat_outlined, color: FP.whatsapp), 'Help & support', 'Chat on WhatsApp · $phone',
                () => launchUrl(Uri.parse('https://wa.me/91$phone'), mode: LaunchMode.externalApplication)),
            row(const Icon(Icons.phone_outlined), 'Call us', '+91 $phone', () => launchUrl(Uri.parse('tel:+91$phone'))),
            row(emoji('🔒'), 'Change password', me.email, () => showChangePasswordSheet(context)),
            row(emoji('🗑️'), 'Delete account', 'Permanently remove your account', () {
              final cart = CustomerScope.read(context);
              showDeleteAccountSheet(context,
                  warning: "This permanently deletes your FoodPeto account — your profile, pets, addresses and meal plans will be removed and you'll be logged out everywhere. This can't be undone.",
                  onDeleted: cart.clearCart);
            }),
            row(const Icon(Icons.logout), 'Log out', null, () async {
              CustomerScope.read(context).clearCart();
              await repo.logout();
            }, chevron: false),
          ]),
        ),
      ),
      const SizedBox(height: 20),
      Center(
        child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text('FoodPeto ${updates.installedName != null ? 'app v${updates.installedName}' : 'app'} · ', style: const TextStyle(fontSize: 11.5, color: FP.inkFaint)),
          InkWell(
            onTap: () async {
              final offered = await updates.check();
              if (!offered && context.mounted) toast(context, "You're up to date ✓");
            },
            child: const Text('Check for updates', style: TextStyle(fontSize: 11.5, color: FP.pine, fontWeight: FontWeight.w800)),
          ),
        ]),
      ),
      const SignOff('Happy paws. 🐾'),
    ]);
  }
}
