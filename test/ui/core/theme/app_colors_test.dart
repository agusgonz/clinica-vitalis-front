import 'package:clinica_vitalis_app/ui/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppColors', () {
    test('define correctamente los colores de la paleta Slate', () {
      expect(AppColors.slate50, equals(const Color(0xFFF8FAFC)));
      expect(AppColors.slate100, equals(const Color(0xFFF1F5F9)));
      expect(AppColors.slate200, equals(const Color(0xFFE2E8F0)));
      expect(AppColors.slate400, equals(const Color(0xFF94A3B8)));
      expect(AppColors.slate500, equals(const Color(0xFF64748B)));
      expect(AppColors.slate600, equals(const Color(0xFF475569)));
      expect(AppColors.slate700, equals(const Color(0xFF334155)));
      expect(AppColors.slate800, equals(const Color(0xFF1E293B)));
    });

    test('define correctamente los colores de marca Skybrand', () {
      expect(AppColors.skybrand50, equals(const Color(0xFFF0F9FF)));
      expect(AppColors.skybrand100, equals(const Color(0xFFE0F2FE)));
      expect(AppColors.skybrand200, equals(const Color(0xFFBAE6FD)));
      expect(AppColors.skybrand400, equals(const Color(0xFF38BDF8)));
      expect(AppColors.skybrand500, equals(const Color(0xFF0EA5E9)));
      expect(AppColors.skybrand600, equals(const Color(0xFF0284C7)));
      expect(AppColors.skybrand700, equals(const Color(0xFF0369A1)));
      expect(AppColors.skybrand800, equals(const Color(0xFF075985)));
    });

    test('define correctamente los colores semánticos Emerald, Rose, Amber y sombras', () {
      expect(AppColors.emerald50, equals(const Color(0xFFECFDF5)));
      expect(AppColors.emerald100, equals(const Color(0xFFD1FAE5)));
      expect(AppColors.emerald500, equals(const Color(0xFF10B981)));
      expect(AppColors.emerald600, equals(const Color(0xFF059669)));

      expect(AppColors.rose50, equals(const Color(0xFFFFF1F2)));
      expect(AppColors.rose100, equals(const Color(0xFFFFE4E6)));
      expect(AppColors.rose500, equals(const Color(0xFFF43F5E)));
      expect(AppColors.rose600, equals(const Color(0xFFE11D48)));

      expect(AppColors.amber50, equals(const Color(0xFFFFFBEB)));
      expect(AppColors.amber200, equals(const Color(0xFFFDE68A)));
      expect(AppColors.amber600, equals(const Color(0xFFD97706)));
      expect(AppColors.amber700, equals(const Color(0xFFB45309)));
      expect(AppColors.amber800, equals(const Color(0xFF92400E)));

      expect(AppColors.cardShadow, equals(const Color(0x08000000)));
    });
  });
}
