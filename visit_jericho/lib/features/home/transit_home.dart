import 'package:flutter/material.dart';

class TransitHome extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Transit Home')),
      body: Center(
        child: Text(
          'Welcome! Here are quick nearby activities for your short stay.',
        ),
      ),
    );
  }
}
