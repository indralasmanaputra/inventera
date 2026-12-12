'use strict';

/**
 * Baris `users` → JSON AuthUser untuk Flutter.
 *
 * Field identik dengan model Dart `AuthUser { id, name, email, role }`:
 * - id   : STRING (Dart `String id`; menghindari batas presisi angka JS).
 * - role : nilai mesin 'admin' | 'staff' (label tampilan diatur Flutter).
 * - photoUrl : URL absolut foto profil untuk Image.network, atau null.
 * password_hash, is_active & photo_path TIDAK PERNAH ikut dikirim.
 */
const { publicPhotoUrl } = require('../services/photoStorage.service');

function toAuthUser(row) {
  return {
    id: String(row.id),
    name: row.name,
    email: row.email,
    role: row.role,
    photoUrl: publicPhotoUrl(row.photo_path),
  };
}

/**
 * Baris `users` → JSON ManagedUser (Kelola Pengguna, khusus admin):
 *   { id, name, email, role, isActive, photoUrl }
 * password_hash & photo_path tetap TIDAK PERNAH dikirim.
 */
function toManagedUser(row) {
  return {
    id: String(row.id),
    name: row.name,
    email: row.email,
    role: row.role,
    isActive: Boolean(row.is_active),
    photoUrl: publicPhotoUrl(row.photo_path),
  };
}

module.exports = { toAuthUser, toManagedUser };
