import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../features/leads/domain/lead.dart';
import '../../features/whatsapp/domain/whatsapp.dart';
import '../../features/automations/domain/automation.dart';
import '../../features/credits/domain/credits.dart';
import '../../features/guests/domain/guest.dart';
import '../../features/plans/domain/add_on.dart';
import '../../features/templates/domain/template.dart';
import 'http_api.dart';
import 'mock_api.dart';

/// Single API surface. The mock implementation is used until the backend (step 2.4) is live.
abstract class ApiService {
  Future<List<Lead>> leads();
  Future<Lead> updateLeadStatus(String id, LeadStatus status);
  Future<List<WaNumber>> waNumbers();
  /// Exchanges the code from Meta Embedded Signup (coexistence flow) for a connected number.
  Future<WaNumber> connectWaNumber(String embeddedSignupCode);
  Future<List<Conversation>> conversations();
  Future<Conversation> sendText(String conversationId, String text);

  // Phase 2 foundation (see docs/api-phase2.md)
  Future<List<AddOn>> addOns();
  /// Returns a Razorpay payment link for the owner's own subscription purchase.
  Future<String> purchaseLink({String? addOnId, String? creditPackId});
  Future<List<Guest>> guests();
  Future<Guest> upsertGuestFromLead(Lead lead);
  Future<Guest> mergeGuests(String keepId, String duplicateId);
  Future<Guest> setOptIn(String guestId, bool optIn, String source);
  Future<List<WaTemplate>> templates();
  Future<WaTemplate> submitTemplate(WaTemplate t);
  Future<CreditWallet> wallet();
  Future<List<CreditPack>> creditPacks();
  Future<CreditPricing> creditPricing();
  Future<List<AutomationRule>> automations();
  Future<AutomationRule> saveAutomation(AutomationRule r);
  Future<List<AutomationRun>> automationRuns();
}

/// Real backend when built with --dart-define=API_BASE=..., otherwise sample data.
final apiProvider = Provider<ApiService>((_) => useRealApi ? HttpApi() : MockApi());
