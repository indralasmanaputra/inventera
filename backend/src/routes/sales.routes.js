'use strict';

const { Router } = require('express');

const controller = require('../controllers/sale.controller');
const { requireAuth } = require('../middleware/auth');

const router = Router();

router.use(requireAuth);
router.get('/', controller.listSales);
router.get('/:id', controller.getSale);
router.post('/', controller.checkout);

module.exports = router;
