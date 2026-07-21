using { sinova.expenses as db } from '../db/schema';

@requires: 'authenticated-user'
service ExpenseService {

  @UI.headerInfo: {
    typeName: 'Funcionário',
    typeNamePlural: 'Funcionários',
    title: { value: 'name' }
  }
  @UI.lineItem: [
    { value: name },
    { value: email },
    { value: role }
  ]
  entity Employees as projection on db.Employees;

  // não usar '*' para Manager aqui: '*' libera TODAS as actions (inclusive submit),
  // já que @restrict é avaliado em OR — a lista explícita é o que de fato bloqueia o Manager de dar submit
  @restrict: [
    { grant: 'CREATE',                     to: 'Employee' },
    { grant: ['READ', 'UPDATE'],           to: 'Employee', where: 'employee.email = $user.email' },
    { grant: ['READ', 'UPDATE', 'DELETE'], to: 'Manager' }
  ]
  @UI.headerInfo: {
    typeName: 'Relatório de Despesa',
    typeNamePlural: 'Relatórios de Despesa',
    title: { value: 'description' },
    description: { value: 'status' }
  }
  @UI.selectionFields: [ status, employee_ID ]
  @UI.lineItem: [
    { value: description, label: 'Descrição' },
    { value: employee.name, label: 'Funcionário' },
    { value: status, label: 'Status', criticality: statusCriticality },
    { value: totalAmount, label: 'Total (BRL)' },
    { value: createdAt, label: 'Criado em' }
  ]
  @UI.facets: [
    {
      $Type: 'UI.ReferenceFacet',
      ID: 'GeneralInfo',
      Label: 'Dados Gerais',
      Target: '@UI.FieldGroup#GeneralInfo'
    },
    {
      $Type: 'UI.ReferenceFacet',
      ID: 'Items',
      Label: 'Itens de Despesa',
      Target: 'items/@UI.LineItem'
    },
    {
      $Type: 'UI.ReferenceFacet',
      ID: 'Approvals',
      Label: 'Aprovações',
      Target: 'approvals/@UI.LineItem'
    }
  ]
  @UI.fieldGroup#GeneralInfo: {
    Data: [
      { Value: description, Label: 'Descrição' },
      { Value: employee_ID, Label: 'Funcionário' },
      { Value: status, Label: 'Status' },
      { Value: totalAmount, Label: 'Total (BRL)' }
    ]
  }
  entity ExpenseReports as projection on db.ExpenseReports {
    *,
    // campo virtual de UI: mapeia status pro semântico de cor do Fiori (criticality)
    case
      when status = 'Approved'  then 3
      when status = 'Rejected'  then 1
      when status = 'Submitted' then 2
      else 0
    end as statusCriticality : Integer
  } actions {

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
  @UI.lineItem: [
    { value: category, label: 'Categoria' },
    { value: description, label: 'Descrição' },
    { value: amount, label: 'Valor' },
    { value: currency, label: 'Moeda' },
    { value: amountBRL, label: 'Valor (BRL)' },
    { value: expenseDate, label: 'Data' }
  ]
  // categoria é enum (CategoryEnum) — o CAP já anota @assert.range automaticamente,
  // e o Fiori Elements exibe isso como value help de lista fixa, sem entidade extra
  entity ExpenseItems as projection on db.ExpenseItems;

  @restrict: [
    { grant: 'READ',                       to: ['Employee', 'Manager'] },
    { grant: ['CREATE', 'UPDATE', 'DELETE'], to: 'Manager' }
  ]
  @UI.lineItem: [
    { value: approver.name, label: 'Aprovador' },
    { value: decision, label: 'Decisão' },
    { value: comment, label: 'Comentário' },
    { value: decidedAt, label: 'Decidido em' }
  ]
  entity Approvals as projection on db.Approvals;
}
