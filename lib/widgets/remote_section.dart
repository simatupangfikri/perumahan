import 'package:flutter/material.dart';
import '../app/services/auth_service.dart';

class RemoteSection<T> extends StatelessWidget {
  const RemoteSection(
      {super.key,
      required this.future,
      required this.retry,
      required this.builder});
  final Future<T> future;
  final VoidCallback retry;
  final Widget Function(T data) builder;

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
        future: future,
        builder: (_, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(
                child: Padding(
                    padding: EdgeInsets.all(20),
                    child: CircularProgressIndicator()));
          }
          if (snapshot.hasError) {
            return Column(mainAxisSize: MainAxisSize.min, children: [
              Text(appError(snapshot.error!)),
              TextButton(onPressed: retry, child: const Text('Coba lagi')),
            ]);
          }
          return builder(snapshot.requireData);
        },
      );
}
