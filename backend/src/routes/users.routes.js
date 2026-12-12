'use strict';

/** Kelola pengguna — seluruhnya khusus admin. */
const { Router } = require('express');

const controller = require('../controllers/user.controller');
const { requireAuth, requireRole } = require('../middleware/auth');
const { Roles } = require('../constants/roles');

const router = Router();

router.use(requireAuth, requireRole(Roles.ADMIN));
router.get('/', controller.listUsers);
router.post('/', controller.createUser);
router.put('/:id', controller.updateUser);
router.put('/:id/password', controller.resetPassword);

module.exports = router;
