'use strict';

const { Router } = require('express');

const controller = require('../controllers/product.controller');
const { requireAuth } = require('../middleware/auth');

const router = Router();

router.use(requireAuth);
router.get('/', controller.listCategories);

module.exports = router;
