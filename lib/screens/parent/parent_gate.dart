import 'dart:math';

import 'package:flutter/material.dart';

import '../../services/store.dart';
import 'parent_home.dart';

/// Child lock, stage two: a multiplication question a 2-year-old cannot
/// answer. (Stage one is holding the corner button for three seconds.)
class ParentGateScreen extends StatefulWidget {
  const ParentGateScreen({super.key, required this.store});
  final Store store;

  @override
  State<ParentGateScreen> createState() => _ParentGateScreenState();
}

class _ParentGateScreenState extends State<ParentGateScreen> {
  late final int _a = 3 + Random().nextInt(6);
  late final int _b = 3 + Random().nextInt(6);
  final _controller = TextEditingController();
  String? _error;

  void _check() {
    if (int.tryParse(_controller.text.trim()) == _a * _b) {
      Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
        builder: (_) => ParentHomeScreen(store: widget.store),
      ));
    } else {
      setState(() => _error = 'Not quite — try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Grown-ups only')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('To keep settings away from little hands, please answer:'),
            const SizedBox(height: 16),
            Text('What is $_a × $_b?',
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 16),
            TextField(
              controller: _controller,
              keyboardType: TextInputType.number,
              autofocus: true,
              decoration: InputDecoration(
                border: const OutlineInputBorder(),
                errorText: _error,
              ),
              onSubmitted: (_) => _check(),
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: _check, child: const Text('Enter')),
          ],
        ),
      ),
    );
  }
}
