import 'package:clinica_vitalis_app/ui/core/theme/app_colors.dart';
import 'package:clinica_vitalis_app/ui/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppTheme', () {
    test(
      'configura tema Material 3 con colores oficiales de Clínica Vitalis',
      () {
        final theme = AppTheme.lightTheme;

        expect(theme.useMaterial3, isTrue);
        expect(theme.colorScheme.primary, equals(AppColors.skybrand600));
        expect(theme.scaffoldBackgroundColor, equals(AppColors.slate50));
        expect(theme.colorScheme.surface, equals(Colors.white));
        expect(theme.cardTheme.shape, isA<RoundedRectangleBorder>());
      },
    );

    test('establece tamaño táctil mínimo ergonómico de 48dp en botones', () {
      final theme = AppTheme.lightTheme;
      final elevatedBtnStyle = theme.elevatedButtonTheme.style;
      final outlinedBtnStyle = theme.outlinedButtonTheme.style;

      expect(
        elevatedBtnStyle?.minimumSize?.resolve({}),
        equals(const Size(48, 48)),
      );
      expect(
        outlinedBtnStyle?.minimumSize?.resolve({}),
        equals(const Size(48, 48)),
      );
    });

    test('configura densidad visual adaptativa por plataforma', () {
      final theme = AppTheme.lightTheme;

      expect(
        theme.visualDensity,
        equals(VisualDensity.adaptivePlatformDensity),
      );
    });

    test(
      'unifica NavigationBar, NavigationRail, TabBar, Dialog y SegmentedButton',
      () {
        final theme = AppTheme.lightTheme;

        expect(theme.navigationBarTheme.backgroundColor, equals(Colors.white));
        expect(
          theme.navigationBarTheme.indicatorColor,
          equals(AppColors.skybrand100),
        );
        expect(theme.navigationRailTheme.backgroundColor, equals(Colors.white));
        expect(
          theme.navigationRailTheme.indicatorColor,
          equals(AppColors.skybrand100),
        );
        expect(theme.tabBarTheme.labelColor, equals(AppColors.skybrand700));
        expect(theme.tabBarTheme.indicatorColor, equals(AppColors.skybrand600));
        expect(theme.dialogTheme.backgroundColor, equals(Colors.white));
        expect(theme.dividerTheme.color, equals(AppColors.slate200));
      },
    );
  });
}
