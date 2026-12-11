import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import 'core/config/api_config.dart';
import 'core/network/api_client.dart';
import 'core/network/token_storage.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/data/api_auth_repository.dart';
import 'features/auth/data/demo_auth_repository.dart';
import 'features/auth/domain/auth_repository.dart';
import 'features/inventory/data/api_inventory_repository.dart';
import 'features/inventory/data/image_picker_product_photo_picker.dart';
import 'features/inventory/data/in_memory_inventory_repository.dart';

/// Root aplikasi INVENTERA.
class InventeraApp extends StatefulWidget {
  const InventeraApp({super.key});

  @override
  State<InventeraApp> createState() => _InventeraAppState();
}

class _InventeraAppState extends State<InventeraApp> {
  // Composition root: hanya aplikasi nyata yang memakai galeri/kamera dan
  // server sungguhan. Bawaan `createAppRouter` (dipakai pengujian) tetap
  // pemilih "belum tersedia" dan autentikasi demo.
  //
  // Autentikasi & inventaris: server (Api*) kecuali dibangun dengan
  // `--dart-define=DEMO_MODE=true`. Beranda & Laporan Stok dihitung dari
  // inventaris server. Penjualan masih demo sampai tahap berikutnya, dengan
  // inventaris demo TERPISAH agar checkout demo tidak mengubah stok server.
  final ApiClient? _api = ApiConfig.demoMode ? null : ApiClient(tokenStorage: const SecureTokenStorage());

  late final AuthRepository _auth = _api == null ? const DemoAuthRepository() : ApiAuthRepository(client: _api);

  late final ApiInventoryRepository? _inventory = _api == null ? null : ApiInventoryRepository(client: _api);

  late final GoRouter _router = createAppRouter(
    authRepository: _auth,
    // `null` (mode demo) → repository memori bawaan router, dipakai bersama penjualan.
    inventoryRepository: _inventory,
    salesInventoryRepository: _inventory == null ? null : InMemoryInventoryRepository(),
    photoPicker: ImagePickerProductPhotoPicker(),
  );

  @override
  void dispose() {
    _router.dispose();
    final auth = _auth;
    if (auth is ApiAuthRepository) auth.dispose();
    _inventory?.dispose();
    _api?.close();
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
