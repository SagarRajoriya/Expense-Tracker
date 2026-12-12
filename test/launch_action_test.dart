import 'package:expense_tracker/services/widget_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Parses an SMS notification payload with an amount', () {
    final launch = LaunchAction.fromArguments({
      'action': WidgetService.actionAddFromSms,
      'amount': '250.00',
    });
    expect(launch, isNotNull);
    expect(launch!.action, WidgetService.actionAddFromSms);
    expect(launch.amount, 250.0);
  });

  test('Parses a widget payload without an amount', () {
    final launch = LaunchAction.fromArguments({'action': 'add_expense'});
    expect(launch!.action, WidgetService.actionAddExpense);
    expect(launch.amount, isNull);
  });

  test('Rejects unusable payloads', () {
    expect(LaunchAction.fromArguments(null), isNull);
    expect(LaunchAction.fromArguments({'amount': '5'}), isNull);
  });
}
