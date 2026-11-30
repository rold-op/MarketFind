import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import '../../routing/route_names.dart';
import '../../widgets/marketfind_logo.dart';

class AuthPlaceholderScreen extends StatelessWidget {
  final String mode;
  const AuthPlaceholderScreen({super.key, required this.mode});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('MARKETFind — $mode')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Center(child: MarketFindLogo(iconSize: 34)),
            const SizedBox(height: 24),
            Text(
              '$mode is currently unavailable.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () => context.go(RouteNames.shopperHome),
              child: const Text('Return to Home'),
            ),
          ],
        ),
      ),
    );
  }
}
