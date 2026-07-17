module.exports = (srv) => {

  // segurança: nunca confia no employee_ID enviado pelo cliente — resolve pelo usuário autenticado
  // precisa rodar ANTES da validação genérica de @mandatory do CAP, por isso o prepend
  srv.prepend(() => {
    srv.before('CREATE', 'ExpenseReports', async (req) => {
      const { Employees } = srv.entities;
      const employee = await SELECT.one.from(Employees).where({ email: req.user.attr.email });

      if (!employee) {
        req.reject(403, 'Nenhum funcionário cadastrado para o usuário autenticado.');
      }

      req.data.employee_ID = employee.ID;
      req.data.status = 'Draft';
    });
  });

  // action custom: dispara transição de estado, equivalente a um endpoint de ação numa view Python
  srv.on('submit', 'ExpenseReports', async (req) => {
    const { ExpenseReports } = srv.entities;
    const report = await SELECT.one.from(ExpenseReports, req.params[0]);

    if (report.status !== 'Draft') {
      req.reject(400, `Não é possível enviar um relatório com status "${report.status}".`);
    }

    await UPDATE(ExpenseReports, req.params[0]).with({ status: 'Submitted' });
    return SELECT.one.from(ExpenseReports, req.params[0]);
  });

  srv.on('approve', 'ExpenseReports', async (req) => {
    const { ExpenseReports } = srv.entities;
    const report = await SELECT.one.from(ExpenseReports, req.params[0]);

    if (report.status !== 'Submitted') {
      req.reject(400, `Só é possível aprovar relatórios com status "Submitted".`);
    }

    await UPDATE(ExpenseReports, req.params[0]).with({ status: 'Approved' });
    return SELECT.one.from(ExpenseReports, req.params[0]);
  });

  srv.on('decline', 'ExpenseReports', async (req) => {
    const { ExpenseReports } = srv.entities;
    const report = await SELECT.one.from(ExpenseReports, req.params[0]);

    if (report.status !== 'Submitted') {
      req.reject(400, `Só é possível rejeitar relatórios com status "Submitted".`);
    }

    await UPDATE(ExpenseReports, req.params[0]).with({ status: 'Rejected' });
    return SELECT.one.from(ExpenseReports, req.params[0]);
  });
};
