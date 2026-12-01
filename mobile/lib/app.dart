import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/inventory/data/image_picker_product_photo_picker.dart';

/// Root aplikasi INVENTERA.
class InventeraApp extends StatefulWidget {
  const InventeraApp({super.key});

  @override
  State<InventeraApp> createState() => _InventeraAppState();
}

class _InventeraAppState extends State<InventeraApp> {
  // Composition root: hanya aplikasi nyata yang memakai galeri/kamera sungguhan.
  // Bawaan `createAppRouter` (dipakai pengujian) tetap pemilih "belum tersedia".
  late final GoRouter _router = createAppRouter(photoPicker: ImagePickerProductPhotoPicker());

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.systemOverlay,
      child: MaterialApp.router(
        title: 'Inventera',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        routerConfig: _router,
      ),
    );
  }
}
