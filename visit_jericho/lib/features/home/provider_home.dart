import 'package:flutter/material.dart';

class ProviderHome extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Provider Dashboard')),
      body: Center(
          child: Text('Provider area — manage your offers and bookings')),
    );
  }
}
