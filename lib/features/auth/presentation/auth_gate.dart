import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../dashboard/presentation/main_shell_page.dart';
import 'login_page.dart';

class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateStreamProvider);
    final fallbackUser = ref.watch(authServiceProvider).currentUser;

    return authState.when(
      data: (state) {
        final session = state.session;
        if (session != null) {
          return const MainShellPage();
        }
        return const LoginPage();
      },
      loading: () {
        if (fallbackUser != null) {
          return const MainShellPage();
        }
        return const Scaffold(
          body: Center(
            child: CircularProgressIndicator(),
          ),
        );
      },
      error: (_, _) => const LoginPage(),
    );
  }
}
