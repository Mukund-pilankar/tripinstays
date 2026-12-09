import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../features/leads/domain/lead.dart';
import '../../features/whatsapp/domain/whatsapp.dart';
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
}

final apiProvider = Provider<ApiService>((_) => MockApi());
