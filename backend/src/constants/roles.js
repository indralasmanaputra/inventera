'use strict';

/** Role pengguna — identik dengan ENUM `users.role` di schema.sql. */
const Roles = Object.freeze({
  ADMIN: 'admin',
  STAFF: 'staff',
});

const ALL_ROLES = Object.freeze(Object.values(Roles));

module.exports = { Roles, ALL_ROLES };
