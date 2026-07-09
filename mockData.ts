
import type {
  AgingRow,
  CashFlowRow,
  DepartmentHealthRow,
  ForecastRow,
  InventoryRow,
  InvoiceSummary,
  KpiDashboard,
  MonthlyIncomeStatementRow,
  StatementRow,
  TransactionAllocation,
  ValidationIssue,
} from "../types";

export const months = ["2026-03", "2026-04", "2026-05", "2026-06", "2026-07"];

export const mockKpis: KpiDashboard = {
  period: "2026-07",
  revenue: 15000,
  gross_profit: 15000,
  net_income: 5050,
  gross_margin_pct: 100,
  net_margin_pct: 33.67,
  net_cash_change: 5050,
  cash_and_bank: 5050,
  accounts_receivable: 10000,
  accounts_payable: 0,
  inventory: 750,
  current_ratio: 2.4,
  quick_ratio: 2.1,
  debt_to_equity: 0.3,
  dso_days: 21,
  dpo_days: 18,
  cash_runway_months: null,
  overall_health_status: "Healthy",
};

export const mockMonthlyIS: MonthlyIncomeStatementRow[] = [
  { period: "2026-03", revenue: 9200, cogs: 2900, gross_profit: 6300, expenses: 5100, net_income: 1200 },
  { period: "2026-04", revenue: 10800, cogs: 3300, gross_profit: 7500, expenses: 5500, net_income: 2000 },
  { period: "2026-05", revenue: 12600, cogs: 3800, gross_profit: 8800, expenses: 6100, net_income: 2700 },
  { period: "2026-06", revenue: 13750, cogs: 4100, gross_profit: 9650, expenses: 6900, net_income: 2750 },
  { period: "2026-07", revenue: 15000, cogs: 0, gross_profit: 15000, expenses: 9950, net_income: 5050 },
];

export const mockIncomeStatement: StatementRow[] = [
  { line_item: "Revenue", amount: 15000 },
  { line_item: "Cost of Goods Sold", amount: 0 },
  { line_item: "Gross Profit", amount: 15000 },
  { line_item: "Operating / Other Expenses", amount: -9950 },
  { line_item: "Net Income", amount: 5050 },
];

export const mockBalanceSheet: StatementRow[] = [
  { line_item: "Assets", amount: 15800 },
  { line_item: "Liabilities", amount: 0 },
  { line_item: "Equity", amount: 10000 },
  { line_item: "Retained Earnings / Current Profit", amount: 5800 },
  { line_item: "Total Equity", amount: 15800 },
  { line_item: "Balance Check Difference", amount: 0 },
];

export const mockCashFlow: CashFlowRow[] = [
  { cash_flow_category: "Operating", cash_change: 5050 },
  { cash_flow_category: "Investing", cash_change: 0 },
  { cash_flow_category: "Financing", cash_change: 0 },
  { cash_flow_category: "Net Cash Change", cash_change: 5050 },
];

export const mockTransactions: TransactionAllocation[] = [
  {
    raw_transaction_id: 1,
    transaction_date: "2026-07-01",
    description: "Stripe payout July sales",
    counterparty_name: "Stripe",
    reference_no: "ST-001",
    amount: 15000,
    transaction_direction: "INFLOW",
    bank_account_code: "1010",
    mapped_account_code: "4000",
    mapped_department_code: "SALES",
    cash_flow_category: "Operating",
    allocation_rule_name: "Card / Payment Processor Sales",
    confidence_score: 95,
    needs_review: 0,
    review_status: "UNREVIEWED",
  },
  {
    raw_transaction_id: 2,
    transaction_date: "2026-07-02",
    description: "Google Ads campaign spend",
    counterparty_name: "Google",
    reference_no: "GA-001",
    amount: -1800,
    transaction_direction: "OUTFLOW",
    bank_account_code: "1010",
    mapped_account_code: "6000",
    mapped_department_code: "MKT",
    cash_flow_category: "Operating",
    allocation_rule_name: "Marketing - Google Ads",
    confidence_score: 95,
    needs_review: 0,
    review_status: "UNREVIEWED",
  },
  {
    raw_transaction_id: 3,
    transaction_date: "2026-07-03",
    description: "Office rent July",
    counterparty_name: "Office Landlord",
    reference_no: "RENT-001",
    amount: -2500,
    transaction_direction: "OUTFLOW",
    bank_account_code: "1010",
    mapped_account_code: "6030",
    mapped_department_code: "ADMIN",
    cash_flow_category: "Operating",
    allocation_rule_name: "Rent",
    confidence_score: 90,
    needs_review: 0,
    review_status: "UNREVIEWED",
  },
  {
    raw_transaction_id: 4,
    transaction_date: "2026-07-04",
    description: "Software subscription CRM",
    counterparty_name: "SaaS Vendor",
    reference_no: "SUB-001",
    amount: -450,
    transaction_direction: "OUTFLOW",
    bank_account_code: "1010",
    mapped_account_code: "6010",
    mapped_department_code: "IT",
    cash_flow_category: "Operating",
    allocation_rule_name: "Software Subscription",
    confidence_score: 85,
    needs_review: 0,
    review_status: "UNREVIEWED",
  },
  {
    raw_transaction_id: 5,
    transaction_date: "2026-07-05",
    description: "Payroll July",
    counterparty_name: "Payroll Provider",
    reference_no: "PAY-001",
    amount: -5200,
    transaction_direction: "OUTFLOW",
    bank_account_code: "1010",
    mapped_account_code: "6100",
    mapped_department_code: "HR",
    cash_flow_category: "Operating",
    allocation_rule_name: "Payroll",
    confidence_score: 90,
    needs_review: 0,
    review_status: "UNREVIEWED",
  },
  {
    raw_transaction_id: 6,
    transaction_date: "2026-07-06",
    description: "Unknown vendor charge",
    counterparty_name: "Unknown Vendor",
    reference_no: "UNK-001",
    amount: -375,
    transaction_direction: "OUTFLOW",
    bank_account_code: "1010",
    mapped_account_code: "9999",
    mapped_department_code: null,
    cash_flow_category: "Unclassified",
    allocation_rule_name: "No Rule Matched",
    confidence_score: 0,
    needs_review: 1,
    review_status: "UNREVIEWED",
  },
];

export const mockArAging: AgingRow[] = [
  {
    invoice_no: "INV-0001",
    customer_code: "CUST-001",
    invoice_date: "2026-07-01",
    due_date: "2026-07-31",
    total_amount: 10000,
    paid_amount: 0,
    outstanding_amount: 10000,
    days_overdue: 0,
    aging_bucket: "Current",
  },
];

export const mockApAging: AgingRow[] = [
  {
    bill_no: "BILL-0001",
    supplier_code: "SUP-003",
    bill_date: "2026-07-04",
    due_date: "2026-07-18",
    total_amount: 450,
    paid_amount: 450,
    outstanding_amount: 0,
    days_overdue: 0,
    aging_bucket: "Paid",
  },
];

export const mockInventory: InventoryRow[] = [
  {
    warehouse_code: "MAIN",
    sku: "SKU-001",
    product_name: "Product A",
    product_category: "Core",
    quantity_on_hand: 25,
    inventory_value: 750,
    average_unit_cost: 30,
    reorder_point: 20,
    reorder_quantity: 100,
    needs_reorder: false,
  },
  {
    warehouse_code: "MAIN",
    sku: "SKU-002",
    product_name: "Product B",
    product_category: "Accessories",
    quantity_on_hand: 8,
    inventory_value: 320,
    average_unit_cost: 40,
    reorder_point: 15,
    reorder_quantity: 75,
    needs_reorder: true,
  },
];

export const mockDepartmentHealth: DepartmentHealthRow[] = [
  { department_code: "SALES", revenue: 15000, cogs: 0, expenses: 0, contribution_profit: 15000, contribution_margin_pct: 100, department_health_status: "Healthy" },
  { department_code: "MKT", revenue: 0, cogs: 0, expenses: 1800, contribution_profit: -1800, contribution_margin_pct: null, department_health_status: "Cost Center" },
  { department_code: "ADMIN", revenue: 0, cogs: 0, expenses: 2500, contribution_profit: -2500, contribution_margin_pct: null, department_health_status: "Cost Center" },
  { department_code: "IT", revenue: 0, cogs: 0, expenses: 450, contribution_profit: -450, contribution_margin_pct: null, department_health_status: "Cost Center" },
  { department_code: "HR", revenue: 0, cogs: 0, expenses: 5200, contribution_profit: -5200, contribution_margin_pct: null, department_health_status: "Cost Center" },
];

export const mockForecast: ForecastRow[] = Array.from({ length: 24 }, (_, index) => {
  const monthNo = index + 1;
  const baseRevenue = 15000;
  const revenue = baseRevenue * Math.pow(1.02, monthNo);
  const cogs = revenue * 0.45;
  const grossProfit = revenue - cogs;
  const opex = 9950 * Math.pow(1.01, monthNo);
  const netIncome = grossProfit - opex;
  return {
    forecast_month: new Date(2026, 6 + monthNo, 1).toISOString().slice(0, 10),
    month_no: monthNo,
    forecast_revenue: Math.round(revenue * 100) / 100,
    forecast_cogs: Math.round(cogs * 100) / 100,
    forecast_gross_profit: Math.round(grossProfit * 100) / 100,
    forecast_opex: Math.round(opex * 100) / 100,
    forecast_net_income: Math.round(netIncome * 100) / 100,
    forecast_capex: 0,
    forecast_debt_payment: 0,
    forecast_net_cash_after_capex_debt: Math.round(netIncome * 100) / 100,
  };
});

export const mockValidationIssues: ValidationIssue[] = [
  {
    check_name: "Bank transactions requiring review",
    issue_count: 1,
    severity: "high",
    owner_role: "Accountant",
    recommended_action: "Review suspense account transactions and update allocation rules.",
  },
  {
    check_name: "Inventory below reorder point",
    issue_count: 1,
    severity: "medium",
    owner_role: "Operations + Finance",
    recommended_action: "Create purchase order or adjust reorder threshold.",
  },
  {
    check_name: "Balance sheet imbalance periods",
    issue_count: 0,
    severity: "critical",
    owner_role: "Finance Controller",
    recommended_action: "No action required.",
  },
];

export const mockInvoices: InvoiceSummary[] = [
  {
    invoice_no: "INV-0001",
    customer_code: "CUST-001",
    customer_name: "Alpha Trading",
    invoice_date: "2026-07-01",
    due_date: "2026-07-31",
    total_amount: 10000,
    paid_amount: 0,
    outstanding_amount: 10000,
    status: "ISSUED",
  },
  {
    invoice_no: "INV-0002",
    customer_code: "CUST-002",
    customer_name: "Beta Services",
    invoice_date: "2026-07-08",
    due_date: "2026-07-23",
    total_amount: 5000,
    paid_amount: 5000,
    outstanding_amount: 0,
    status: "PAID",
  },
];
