import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api/api_service.dart';
import '../domain/whatsapp.dart';

final waNumbersProvider = FutureProvider<List<WaNumber>>((ref) => ref.watch(apiProvider).waNumbers());
final conversationsProvider = FutureProvider<List<Conversation>>((ref) => ref.watch(apiProvider).conversations());
