// lib/screens/common/dev_counter_page.dart
import 'package:flutter/material.dart';

class DevCounterPage extends StatefulWidget {
  static const route = '/dev-counter';
  const DevCounterPage({super.key});

  @override
  State<DevCounterPage> createState() => _DevCounterPageState();
}

class _DevCounterPageState extends State<DevCounterPage> {
  int _counter = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Dev Counter')),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('You have pushed the button this many times:'),
            Text(
              '$_counter',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => setState(() => _counter++),
        tooltip: 'Increment',
        child: const Icon(Icons.add),
      ),
    );
  }
}
