'use strict';

const { Router } = require('express');

const productController = require('../controllers/product.controller');
const controller = require('../controllers/category.controller');
const { requireAuth, requireRole } = require('../middleware/auth');
const { Roles } = require('../constants/roles');

const router = Router();

router.use(requireAuth);
router.get('/', productController.listCategories);
// Kelola kategori khusus admin.
router.post('/', requireRole(Roles.ADMIN), controller.createCategory);
router.put('/:id', requireRole(Roles.ADMIN), controller.renameCategory);
router.delete('/:id', requireRole(Roles.ADMIN), controller.deleteCategory);

module.exports = router;
