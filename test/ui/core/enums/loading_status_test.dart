import 'package:clinica_vitalis_app/ui/core/enums/loading_status.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LoadingStatus', () {
    test('define los estados initial, loading, success y error', () {
      expect(
        LoadingStatus.values,
        equals([
          LoadingStatus.initial,
          LoadingStatus.loading,
          LoadingStatus.success,
          LoadingStatus.error,
        ]),
      );
    });
  });
}
