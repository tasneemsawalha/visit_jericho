import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

void safeBack(BuildContext context, {required String fallbackRoute}) {
  if (context.canPop()) {
    context.pop();
    return;
  }

  context.go(fallbackRoute);
}

void safeBackWithResult<T>(
  BuildContext context,
  T result, {
  required String fallbackRoute,
}) {
  if (context.canPop()) {
    context.pop(result);
    return;
  }

  context.go(fallbackRoute);
}
