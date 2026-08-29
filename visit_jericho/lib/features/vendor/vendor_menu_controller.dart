import 'package:flutter/material.dart';

final GlobalKey<ScaffoldState> vendorScaffoldKey =
    GlobalKey<ScaffoldState>();

void openVendorMenu({
  required bool isArabic,
}) {
  final scaffoldState =
      vendorScaffoldKey.currentState;

  if (isArabic) {
    scaffoldState?.openEndDrawer();
  } else {
    scaffoldState?.openDrawer();
  }
}