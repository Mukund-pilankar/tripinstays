import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api/api_service.dart';
import 'automations/domain/automation.dart';
import 'credits/domain/credits.dart';
import 'guests/domain/guest.dart';
import 'plans/domain/add_on.dart';
import 'templates/domain/template.dart';

final addOnsProvider = FutureProvider<List<AddOn>>((ref) => ref.watch(apiProvider).addOns());
final guestsProvider = FutureProvider<List<Guest>>((ref) => ref.watch(apiProvider).guests());
final templatesProvider = FutureProvider<List<WaTemplate>>((ref) => ref.watch(apiProvider).templates());
final walletProvider = FutureProvider<CreditWallet>((ref) => ref.watch(apiProvider).wallet());
final creditPacksProvider = FutureProvider<List<CreditPack>>((ref) => ref.watch(apiProvider).creditPacks());
final automationsProvider = FutureProvider<List<AutomationRule>>((ref) => ref.watch(apiProvider).automations());
final automationRunsProvider = FutureProvider<List<AutomationRun>>((ref) => ref.watch(apiProvider).automationRuns());
