import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// بيحمّل خطوط التطبيق الحقيقية (Cairo وPlex) في التستات، عشان القياسات
/// والنصوص تطلع زي الموبايل بدل خط التست الافتراضي اللي بيكبّر كل حرف.
Future<void> loadAppFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  Future<ByteData> read(String p) async =>
      ByteData.sublistView(File(p).readAsBytesSync());

  final cairo = FontLoader('Cairo')
    ..addFont(read('assets/fonts/cairo_semibold.ttf'))
    ..addFont(read('assets/fonts/cairo_extrabold.ttf'))
    ..addFont(read('assets/fonts/cairo_black.ttf'));
  await cairo.load();

  final plex = FontLoader('Plex')
    ..addFont(read('assets/fonts/plex_regular.ttf'))
    ..addFont(read('assets/fonts/plex_medium.ttf'))
    ..addFont(read('assets/fonts/plex_semibold.ttf'));
  await plex.load();

  final root = Platform.environment['FLUTTER_ROOT'] ?? '/tmp/flutter';
  final icons = File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (icons.existsSync()) {
    final f = FontLoader('MaterialIcons')..addFont(read(icons.path));
    await f.load();
  }
}
