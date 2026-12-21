import 'package:flutter/material.dart';
import 'package:view_once/view_once.dart';

void main() => runApp(const ExampleApp());

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'view_once example',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.teal),
      home: const ChatScreen(),
    );
  }
}

class Message {
  Message({required this.id, required this.text, this.expiresAt});

  final int id;
  final String text;

  /// When set, the message disappears at this time.
  final DateTime? expiresAt;
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final List<Message> _messages = [];
  int _nextId = 0;

  // In a real app this would be saved, for example in a database.
  bool _photoViewed = false;

  @override
  void initState() {
    super.initState();
    _addMessage('This message stays.');
    _addMessage('This one disappears in 5 seconds.', seconds: 5);
    _addMessage('And this one in 10 seconds.', seconds: 10);
  }

  void _addMessage(String text, {int? seconds}) {
    _messages.add(
      Message(
        id: _nextId++,
        text: text,
        expiresAt: seconds == null
            ? null
            : DateTime.now().add(Duration(seconds: seconds)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('view_once')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _Bubble(child: _buildViewOncePhoto()),
          for (final message in _messages) _buildMessage(message),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => setState(
          () => _addMessage('Disappearing message #$_nextId', seconds: 5),
        ),
        icon: const Icon(Icons.timer_outlined),
        label: const Text('Send 5 s message'),
      ),
    );
  }

  Widget _buildMessage(Message message) {
    final bubble = _Bubble(child: Text(message.text));
    final expiresAt = message.expiresAt;
    if (expiresAt == null) return bubble;
    return Vanishing(
      key: ValueKey(message.id),
      expiresAt: expiresAt,
      onVanished: () => setState(() => _messages.remove(message)),
      child: bubble,
    );
  }

  Widget _buildViewOncePhoto() {
    return ViewOnce(
      duration: const Duration(seconds: 5),
      fullscreen: true,
      consumed: _photoViewed,
      onOpened: () => setState(() => _photoViewed = true),
      sealedBuilder: (context, open) => TextButton.icon(
        onPressed: open,
        icon: const Icon(Icons.photo_outlined),
        label: const Text('Photo · tap to view once'),
      ),
      contentBuilder: (context, remaining, close) => Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: ViewOnceProgressBar(
                  remaining: remaining,
                  color: Colors.white,
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  onPressed: close,
                  icon: const Icon(Icons.close, color: Colors.white),
                  tooltip: 'Close',
                ),
              ),
              Expanded(
                // Pinch to zoom.
                child: InteractiveViewer(
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: 3 / 4,
                      child: Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Colors.teal, Colors.indigo],
                          ),
                        ),
                        alignment: Alignment.center,
                        child: const Text(
                          'Secret photo',
                          style: TextStyle(color: Colors.white, fontSize: 24),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      consumedBuilder: (context) => const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.check_circle_outline, size: 18),
          SizedBox(width: 6),
          Text('Photo opened'),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 300),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
          ),
          child: child,
        ),
      ),
    );
  }
}
