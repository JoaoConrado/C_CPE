namespace sinova.expenses;

using { managed, cuid } from '@sap/cds/common';

entity Employees : cuid {
  name  : String(100) @mandatory;
  email : String(150) @mandatory;
  role  : String(20) default 'Employee'; // Employee | Manager

  reports   : Association to many ExpenseReports on reports.employee = $self;
  approvals : Association to many Approvals     on approvals.approver = $self;
}

entity ExpenseReports : cuid, managed {
  description : String(200) @mandatory;
  status      : String(20) default 'Draft'; // Draft | Submitted | Approved | Rejected

  // sem @mandatory: preenchido pelo servidor no before-CREATE a partir do usuário autenticado
  employee : Association to Employees;
  items    : Composition of many ExpenseItems on items.report = $self;
  approvals: Association to many Approvals on approvals.report = $self;

  totalAmount : Decimal(15,2) @readonly;
}

type CategoryEnum : String(40) enum {
  Travel; Meals; Lodging; Other;
} default #Other;

entity ExpenseItems : cuid {
  report      : Association to ExpenseReports @mandatory;
  category    : CategoryEnum @mandatory; // enum vira value help fixo na UI (@assert.range automático)
  description : String(200);
  amount      : Decimal(15,2) @mandatory;
  currency    : String(3) default 'BRL';
  amountBRL   : Decimal(15,2) @readonly; // convertido via serviço externo de câmbio
  expenseDate : Date @mandatory;
}

// Associação n:n entre relatórios e aprovadores (funcionários com role Manager)
entity Approvals : cuid {
  report   : Association to ExpenseReports @mandatory;
  approver : Association to Employees @mandatory;
  decision : String(20) default 'Pending'; // Pending | Approved | Rejected
  comment  : String(200);
  decidedAt: DateTime;
}
