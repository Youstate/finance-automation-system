
import {
  mockApAging,
  mockArAging,
  mockBalanceSheet,
  mockCashFlow,
  mockDepartmentHealth,
  mockForecast,
  mockIncomeStatement,
  mockInventory,
  mockInvoices,
  mockKpis,
  mockMonthlyIS,
  mockTransactions,
  mockValidationIssues,
} from "../data/mockData";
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

const API_BASE = import.meta.env.VITE_API_BASE_URL || "/api";
const USE_MOCKS = String(import.meta.env.VITE_USE_MOCKS ?? "true").toLowerCase() === "true";

async function request<T>(path: string, fallback: T, options?: RequestInit): Promise<T> {
  if (USE_MOCKS) return fallback;

  try {
    const response = await fetch(`${API_BASE}${path}`, {
      headers: { "Content-Type": "application/json" },
      ...options,
    });

    if (!response.ok) throw new Error(`API ${response.status}: ${response.statusText}`);
    return (await response.json()) as T;
  } catch (error) {
    console.warn(`API unavailable for ${path}. Using fallback data.`, error);
    return fallback;
  }
}

export const api = {
  health: () => request("/health", { status: "mock-ok" }),

  login: (email: string, password: string) =>
    request("/auth/login", {
      access_token: "demo-token",
      token_type: "bearer",
      user: {
        email,
        name: "Finance Admin",
        role: "CEO/CFO",
      },
    }, {
      method: "POST",
      body: JSON.stringify({ email, password }),
    }),

  runDemo: () => request("/demo", { status: "demo seeded" }, { method: "POST" }),

  allocate: () => request("/allocate", { status: "allocated", count: mockTransactions.length }, { method: "POST" }),

  kpis: (month: string) => request<KpiDashboard>(`/dashboard/kpis?month=${month}`, mockKpis),

  monthlyIncomeStatement: () =>
    request<MonthlyIncomeStatementRow[]>("/statements/monthly-income-statement", mockMonthlyIS),

  incomeStatement: (month: string) =>
    request<StatementRow[]>(`/statements/income-statement?month=${month}`, mockIncomeStatement),

  balanceSheet: (month: string) =>
    request<StatementRow[]>(`/statements/balance-sheet?month=${month}`, mockBalanceSheet),

  cashFlow: (month: string) =>
    request<CashFlowRow[]>(`/statements/cash-flow?month=${month}`, mockCashFlow),

  transactions: () =>
    request<TransactionAllocation[]>("/transactions/allocated", mockTransactions),

  transactionExceptions: () =>
    request<TransactionAllocation[]>("/transactions/exceptions", mockTransactions.filter((x) => x.needs_review === 1)),

  arAging: () => request<AgingRow[]>("/ar-aging", mockArAging),

  apAging: () => request<AgingRow[]>("/ap-aging", mockApAging),

  inventory: () => request<InventoryRow[]>("/inventory", mockInventory),

  reorderAlerts: () => request<InventoryRow[]>("/inventory/reorder-alerts", mockInventory.filter((x) => x.needs_reorder)),

  departmentHealth: (month: string) =>
    request<DepartmentHealthRow[]>(`/dashboard/department-health?month=${month}`, mockDepartmentHealth),

  forecast: (months = 24) => request<ForecastRow[]>(`/forecast?months=${months}`, mockForecast),

  validation: () => request<ValidationIssue[]>("/validation", mockValidationIssues),

  invoices: () => request<InvoiceSummary[]>("/invoices", mockInvoices),

  exportManagementPack: (month: string) =>
    request<{ path: string; status: string }>(`/exports/management-pack?month=${month}`, {
      path: `exports/management_pack_${month}.xlsx`,
      status: "mock-exported",
    }, { method: "POST" }),
};
