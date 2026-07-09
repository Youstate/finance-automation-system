
import { useEffect, useState } from "react";
import { Sidebar, type PageKey } from "./components/Sidebar";
import { Topbar } from "./components/Topbar";
import { api } from "./lib/api";
import { ControlsPage } from "./pages/ControlsPage";
import { DashboardPage } from "./pages/DashboardPage";
import { DepartmentsPage } from "./pages/DepartmentsPage";
import { ForecastPage } from "./pages/ForecastPage";
import { InventoryPage } from "./pages/InventoryPage";
import { InvoicesPage } from "./pages/InvoicesPage";
import { LoginPage } from "./pages/LoginPage";
import { ReportsPage } from "./pages/ReportsPage";
import { SettingsPage } from "./pages/SettingsPage";
import { StatementsPage } from "./pages/StatementsPage";
import { TransactionsPage } from "./pages/TransactionsPage";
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
} from "./types";

export function App() {
  const [activePage, setActivePage] = useState<PageKey>("dashboard");
  const [month, setMonth] = useState("2026-07");
  const [loading, setLoading] = useState(true);
  const [toast, setToast] = useState<string | null>(null);
  const [user, setUser] = useState<{ email: string; name: string; role: string } | null>(() => {
    const raw = localStorage.getItem("finance_auth_user");
    return raw ? JSON.parse(raw) as { email: string; name: string; role: string } : null;
  });

  const [kpis, setKpis] = useState<KpiDashboard | null>(null);
  const [monthlyIS, setMonthlyIS] = useState<MonthlyIncomeStatementRow[]>([]);
  const [incomeStatement, setIncomeStatement] = useState<StatementRow[]>([]);
  const [balanceSheet, setBalanceSheet] = useState<StatementRow[]>([]);
  const [cashFlow, setCashFlow] = useState<CashFlowRow[]>([]);
  const [transactions, setTransactions] = useState<TransactionAllocation[]>([]);
  const [exceptions, setExceptions] = useState<TransactionAllocation[]>([]);
  const [arAging, setArAging] = useState<AgingRow[]>([]);
  const [apAging, setApAging] = useState<AgingRow[]>([]);
  const [inventory, setInventory] = useState<InventoryRow[]>([]);
  const [departments, setDepartments] = useState<DepartmentHealthRow[]>([]);
  const [forecast, setForecast] = useState<ForecastRow[]>([]);
  const [validation, setValidation] = useState<ValidationIssue[]>([]);
  const [invoices, setInvoices] = useState<InvoiceSummary[]>([]);

  async function refreshData() {
    if (!user) return;
    setLoading(true);
    try {
      const [
        kpiData,
        monthlyData,
        isData,
        bsData,
        cfData,
        txData,
        exceptionsData,
        arData,
        apData,
        invData,
        deptData,
        forecastData,
        validationData,
        invoiceData,
      ] = await Promise.all([
        api.kpis(month),
        api.monthlyIncomeStatement(),
        api.incomeStatement(month),
        api.balanceSheet(month),
        api.cashFlow(month),
        api.transactions(),
        api.transactionExceptions(),
        api.arAging(),
        api.apAging(),
        api.inventory(),
        api.departmentHealth(month),
        api.forecast(24),
        api.validation(),
        api.invoices(),
      ]);

      setKpis(kpiData);
      setMonthlyIS(monthlyData);
      setIncomeStatement(isData);
      setBalanceSheet(bsData);
      setCashFlow(cfData);
      setTransactions(txData);
      setExceptions(exceptionsData);
      setArAging(arData);
      setApAging(apData);
      setInventory(invData);
      setDepartments(deptData);
      setForecast(forecastData);
      setValidation(validationData);
      setInvoices(invoiceData);
    } finally {
      setLoading(false);
    }
  }

  useEffect(() => {
    void refreshData();
  }, [month, user]);

  async function handleRunDemo() {
    await api.runDemo();
    setToast("Demo data loaded.");
    await refreshData();
  }

  async function handleAllocate() {
    await api.allocate();
    setToast("Allocation completed.");
    await refreshData();
  }

  async function handleExport() {
    const result = await api.exportManagementPack(month);
    setToast(`Management pack exported: ${result.path}`);
  }

  function handleLogout() {
    localStorage.removeItem("finance_auth_token");
    localStorage.removeItem("finance_auth_user");
    setUser(null);
  }

  if (!user) {
    return <LoginPage onLogin={setUser} />;
  }

  const page =
    loading || !kpis ? (
      <div className="loading-panel">Loading finance data...</div>
    ) : activePage === "dashboard" ? (
      <DashboardPage kpis={kpis} monthlyIS={monthlyIS} exceptions={exceptions} departmentHealth={departments} />
    ) : activePage === "statements" ? (
      <StatementsPage incomeStatement={incomeStatement} balanceSheet={balanceSheet} cashFlow={cashFlow} monthlyIS={monthlyIS} />
    ) : activePage === "transactions" ? (
      <TransactionsPage transactions={transactions} />
    ) : activePage === "invoices" ? (
      <InvoicesPage invoices={invoices} arAging={arAging} apAging={apAging} />
    ) : activePage === "inventory" ? (
      <InventoryPage inventory={inventory} />
    ) : activePage === "forecast" ? (
      <ForecastPage forecast={forecast} />
    ) : activePage === "departments" ? (
      <DepartmentsPage departments={departments} />
    ) : activePage === "controls" ? (
      <ControlsPage issues={validation} />
    ) : activePage === "reports" ? (
      <ReportsPage month={month} onExport={handleExport} onAllocate={handleAllocate} />
    ) : (
      <SettingsPage />
    );

  return (
    <div className="app-shell">
      <Sidebar active={activePage} onChange={setActivePage} />
      <main className="main-shell">
        <Topbar
          month={month}
          userName={user.name}
          onLogout={handleLogout}
          onMonthChange={setMonth}
          onRunDemo={handleRunDemo}
          onAllocate={handleAllocate}
          onExport={handleExport}
        />
        {toast && (
          <button type="button" className="toast" onClick={() => setToast(null)}>
            {toast}
          </button>
        )}
        {page}
      </main>
    </div>
  );
}
