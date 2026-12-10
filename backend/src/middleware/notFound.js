'use strict';

const ErrorCodes = require('../constants/errorCodes');

/** Handler 404 — dipasang setelah semua route. */
function notFound(req, res) {
  res.status(404).json({
    status: 'error',
    error: {
      code: ErrorCodes.NOT_FOUND,
      message: `Endpoint ${req.method} ${req.originalUrl} tidak ditemukan.`,
    },
  });
}

module.exports = notFound;
