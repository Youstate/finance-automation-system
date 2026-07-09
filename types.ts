
export type HealthStatus =
  | "Healthy"
  | "Cash Flow Risk"
  | "Profitability Risk"
  | "Profitability and Cash Risk"
  | "Needs Review"
  | "Cost Center"
  | "No Data"
  | "Critical";

export type KpiDashboard = {
  period: string;
  revenue: number;
  gross_profit: number;
  net_income: number;
  gross_margin_pct: number | null;
  net_margin_pct: number | null;
  net_cash_change: number;
  cash_and_bank?: number;
  accounts_receivable?: number;
  accounts_payable?: number;
  inventory?: number;
  current_ratio?: number | null;
  quick_ratio?: number | null;
  debt_to_equity?: number | null;
  dso_days?: number | null;
  dpo_days?: number | null;
  cash_runway_months?: number | null;
  overall_health_status: HealthStatus;
};

export type StatementRow = {
  line_item: string;
  amount: number;
};

export type MonthlyIncomeStatementRow = {
  period: string;
  revenue: number;
  cogs: number;
  gross_profit: number;
  expenses: number;
  net_income: number;
};

export type CashFlowRow = {
  cash_flow_category: string;
  cash_change: number;
};

export type TransactionAllocation = {
  raw_transaction_id: number;
  transaction_date: string;
  description: string;
  counterparty_name?: string | null;
  reference_no?: string | null;
  amount: number;
  transaction_direction: "INFLOW" | "OUTFLOW";
  bank_account_code: string;
  mapped_account_code: string;
  mapped_department_code?: string | null;
  cash_flow_category: string;
  allocation_rule_name: string;
  confidence_score: number;
  needs_review: number;
  review_status: "UNREVIEWED" | "APPROVED" | "REJECTED" | "IGNORED";
};

export type AgingRow = {
  invoice_no?: string;
  bill_no?: string;
  customer_code?: string;
  supplier_code?: string;
  invoice_date?: string;
  bill_date?: string;
  due_date: string;
  total_amount: number;
  paid_amount: number;
  outstanding_amount: number;
  days_overdue: number;
  aging_bucket: string;
};

export type InventoryRow = {
  warehouse_code: string;
  sku: string;
  product_name: string;
  product_category?: string;
  quantity_on_hand: number;
  inventory_value: number;
  average_unit_cost: number;
  reorder_point: number;
  reorder_quantity: number;
  needs_reorder: boolean;
};

export type DepartmentHealthRow = {
  department_code: string;
  revenue: number;
  cogs: number;
  expenses: number;
  contribution_profit: number;
  contribution_margin_pct: number | null;
  department_health_status: HealthStatus;
};

export type ForecastRow = {
  forecast_month: string;
  month_no: number;
  forecast_revenue: number;
  forecast_cogs: number;
  forecast_gross_profit: number;
  forecast_opex: number;
  forecast_net_income: number;
  forecast_capex: number;
  forecast_debt_payment: number;
  forecast_net_cash_after_capex_debt: number;
};

export type ValidationIssue = {
  check_name: string;
  issue_count: number;
  severity: "low" | "medium" | "high" | "critical";
  owner_role: string;
  recommended_action: string;
};

export type InvoiceSummary = {
  invoice_no: string;
  customer_code: string;
  customer_name: string;
  invoice_date: string;
  due_date: string;
  total_amount: number;
  paid_amount: number;
  outstanding_amount: number;
  status: string;
};
