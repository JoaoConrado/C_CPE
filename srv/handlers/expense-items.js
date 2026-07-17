const cds = require('@sap/cds');
const { cachedWithRetry } = require('../lib/resilient-call');

module.exports = (srv) => {

  // validação de negócio, equivalente a um clean()/validate() de serializer Python
  srv.before(['CREATE', 'UPDATE'], 'ExpenseItems', (req) => {
    if (req.data.amount <= 0) {
      req.reject(400, 'O valor da despesa deve ser maior que zero.');
    }
  });

  // consumo de serviço externo (Fase 4): converte pra BRL usando taxa de câmbio em tempo real
  srv.before(['CREATE', 'UPDATE'], 'ExpenseItems', async (req) => {
    const currency = req.data.currency || 'BRL';

    if (currency === 'BRL') {
      req.data.amountBRL = req.data.amount;
      return;
    }

    const rate = await cachedWithRetry(
      `rate:${currency}`,
      async () => {
        const exchangeSrv = await cds.connect.to('ExchangeRateService');
        const { rates } = await exchangeSrv.get(`/latest/${currency}`);
        return rates.BRL;
      },
      { fallback: 1, ttlMs: 5 * 60_000 } // fallback: se a API cair, assume 1:1 em vez de travar o request
    );

    req.data.amountBRL = req.data.amount * rate;
  });

  // campo calculado no header a partir dos itens, equivalente a uma @property no Python
  srv.after(['CREATE', 'UPDATE', 'DELETE'], 'ExpenseItems', async (_, req) => {
    const { ExpenseReports, ExpenseItems } = srv.entities;
    const reportId = req.data?.report_ID ?? req.params?.[0]?.report_ID;
    if (!reportId) return;

    const total = await SELECT.one`sum(amountBRL) as total`.from(ExpenseItems).where({ report_ID: reportId });
    await UPDATE(ExpenseReports, reportId).with({ totalAmount: total?.total || 0 });
  });
};
