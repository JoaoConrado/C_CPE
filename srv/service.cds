using { sinova.expenses as db } from '../db/schema';

@requires: 'authenticated-user'
service ExpenseService {

  entity Employees as projection on db.Employees;

  // não usar '*' para Manager aqui: '*' libera TODAS as actions (inclusive submit),
  // já que @restrict é avaliado em OR — a lista explícita é o que de fato bloqueia o Manager de dar submit
  @restrict: [
    { grant: 'CREATE',                     to: 'Employee' },
    { grant: ['READ', 'UPDATE'],           to: 'Employee', where: 'employee.email = $user.email' },
    { grant: ['READ', 'UPDATE', 'DELETE'], to: 'Manager' }
  ]
  entity ExpenseReports as projection on db.ExpenseReports actions {

    @restrict: [{ grant: 'submit', to: 'Employee' }]
    action submit() returns ExpenseReports;

    @restrict: [{ grant: ['approve', 'decline'], to: 'Manager' }]
    action approve(comment: String) returns ExpenseReports;

    @restrict: [{ grant: ['approve', 'decline'], to: 'Manager' }]
    action decline(comment: String) returns ExpenseReports;
  };

  @restrict: [
    { grant: ['READ', 'CREATE', 'UPDATE', 'DELETE'], to: ['Employee', 'Manager'] }
  ]
  entity ExpenseItems as projection on db.ExpenseItems;

  @restrict: [
    { grant: 'READ',                       to: ['Employee', 'Manager'] },
    { grant: ['CREATE', 'UPDATE', 'DELETE'], to: 'Manager' }
  ]
  entity Approvals as projection on db.Approvals;
}
