import 'package:flutter/material.dart';

import '../core/helpers/responsive.dart';
import '../core/localization/language_provider.dart';
import 'router.dart';
import 'theme/app_theme.dart';

class RackAIApp extends StatefulWidget {
  const RackAIApp({super.key});

  @override
  State<RackAIApp> createState() => _RackAIAppState();
}

class _RackAIAppState extends State<RackAIApp> {
  final _langProvider = LanguageProvider();

  @override
  void dispose() {
    _langProvider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LanguageScope(
      provider: _langProvider,
      child: MaterialApp(
        title: 'RackAI',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        initialRoute: AppRoutes.splash,
        onGenerateRoute: AppRouter.generateRoute,
        builder: (context, child) => ResponsiveShell(child: child ?? const SizedBox.shrink()),
      ),
    );
  }
}
