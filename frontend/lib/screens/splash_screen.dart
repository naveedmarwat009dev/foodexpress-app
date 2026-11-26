import 'package:flutter/material.dart';

import '../config/app_theme.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppColors.primary,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.delivery_dining, size: 84, color: Colors.white),
            SizedBox(height: 12),
            Text('FoodExpress',
                style: TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900)),
            SizedBox(height: 4),
            Text('Hot food, delivered fast',
                style: TextStyle(color: Colors.white70, fontSize: 14)),
            SizedBox(height: 32),
            SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
            ),
          ],
        ),
      ),
    );
  }
}
