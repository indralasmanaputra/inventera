'use strict';

/**
 * Baris `users` → JSON AuthUser untuk Flutter.
 *
 * Field identik dengan model Dart `AuthUser { id, name, email, role }`:
 * - id   : STRING (Dart `String id`; menghindari batas presisi angka JS).
 * - role : nilai mesin 'admin' | 'staff' (label tampilan diatur Flutter).
 * password_hash & is_active TIDAK PERNAH ikut dikirim.
 */
function toAuthUser(row) {
  return {
    id: String(row.id),
    name: row.name,
    email: row.email,
    role: row.role,
  };
}

module.exports = { toAuthUser };
