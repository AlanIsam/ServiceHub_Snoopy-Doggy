import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../services/ai_service.dart';

enum AiStatus { idle, loading, success, error }

class AiPage extends StatefulWidget {
  const AiPage({super.key, required this.ai});

  final AiService ai;

  @override
  State<AiPage> createState() => _AiPageState();
}

class _AiPageState extends State<AiPage> {
  final _controller = TextEditingController();
  AiStatus status = AiStatus.idle;
  String answer = '', error = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final prompt = _controller.text.trim();
    // Ignore taps while a request is running (rate limits).
    if (status == AiStatus.loading) return;
    if (prompt.isEmpty) {
      setState(() {
        error = 'Type a question first.';
        status = AiStatus.error;
      });
      return;
    }
    setState(() => status = AiStatus.loading);
    try {
      answer = await widget.ai.ask(prompt);
      status = AiStatus.success;
    } on AiException catch (e) {
      error = e.message;
      status = AiStatus.error;
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final loading = status == AiStatus.loading;
    return Scaffold(
      appBar: AppBar(title: const Text('Ask AI')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _controller,
              minLines: 1,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Ask about your services',
                hintText: 'e.g. Suggest a description for a tutoring service',
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: loading ? null : _send,
              icon: const Icon(Icons.send),
              label: const Text('Send'),
            ),
            const SizedBox(height: 24),
            Expanded(
              child: switch (status) {
                AiStatus.idle => const Center(
                  child: Text('Answers from Gemini appear here.'),
                ),
                AiStatus.loading => const Center(
                  child: CircularProgressIndicator(),
                ),
                AiStatus.success => SingleChildScrollView(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: SelectableText(answer),
                    ),
                  ),
                ),
                AiStatus.error => Column(
                  children: [
                    Text(error, style: const TextStyle(color: Colors.red)),
                    TextButton.icon(
                      onPressed: _send,
                      icon: const Icon(Icons.refresh, color: brand),
                      label: const Text('Retry'),
                    ),
                    // Fallback: keep the last good answer visible.
                    if (answer.isNotEmpty)
                      Text(
                        'Last answer: $answer',
                        style: const TextStyle(color: Colors.black54),
                      ),
                  ],
                ),
              },
            ),
          ],
        ),
      ),
    );
  }
}
