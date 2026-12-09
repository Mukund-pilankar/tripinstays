import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api/api_service.dart';
import '../domain/lead.dart';

final leadsProvider = FutureProvider<List<Lead>>((ref) => ref.watch(apiProvider).leads());
