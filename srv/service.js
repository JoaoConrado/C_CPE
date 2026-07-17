const cds = require('@sap/cds');

// ponto de entrada do serviço — só registra os handlers, igual um urls.py incluindo routers
module.exports = cds.service.impl(async function () {
  require('./handlers/expense-reports')(this);
  require('./handlers/expense-items')(this);
});
