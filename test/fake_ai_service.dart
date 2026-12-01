import 'package:service_hub/services/ai_service.dart';

class FakeAiService implements AiService {
  FakeAiService({this.reply, this.error});

  final String? reply;
  final AiException? error;
  int calls = 0;

  @override
  Future<String> ask(String prompt) async {
    calls++;
    if (error != null) throw error!;
    return reply!;
  }
}
