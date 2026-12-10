'use strict';

const { Router } = require('express');

const controller = require('../controllers/product.controller');
const { requireAuth, requireRole } = require('../middleware/auth');
const { Roles } = require('../constants/roles');
const { productPhotoUpload } = require('../middleware/upload');

const router = Router();

router.use(requireAuth);

router.get('/', controller.listProducts);
// `/lookup` didaftarkan sebelum `/:id` agar tidak dianggap sebagai id barang.
router.get('/lookup', controller.lookupProduct);
router.get('/:id', controller.getProduct);
router.post('/', controller.createProduct);
router.put('/:id', controller.updateProduct);
router.delete('/:id', requireRole(Roles.ADMIN), controller.deleteProduct);
router.post('/:id/stock-adjustments', controller.adjustStock);
router.put('/:id/photo', productPhotoUpload, controller.replacePhoto);
router.delete('/:id/photo', controller.removePhoto);

module.exports = router;
