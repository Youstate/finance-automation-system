
import { Activity, Banknote, CircleDollarSign, LineChart, TrendingDown, TrendingUp } from "lucide-react";
import {
  Area,
  AreaChart,
  Bar,
  BarChart,
  CartesianGrid,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from "recharts";
import { Card } from "../components/Card";
import { DataTable } from "../components/DataTable";
import { KpiCard } from "../components/KpiCard";
import { StatusBadge } from "../components/StatusBadge";
import { currency, percent } from "../lib/format";
import type { DepartmentHealthRow, KpiDashboard, MonthlyIncomeStatementRow, TransactionAllocation } from "../types";

type DashboardPageProps = {
  kpis: KpiDashboard;
  monthlyIS: MonthlyIncomeStatementRow[];
  exceptions: TransactionAllocation[];
  departmentHealth: DepartmentHealthRow[];
};

export function DashboardPage({ kpis, monthlyIS, exceptions, departmentHealth }: DashboardPageProps) {
  const healthTone =
    kpis.overall_health_status === "Healthy"
      ? "success"
      : kpis.overall_health_status.includes("Risk")
        ? "danger"
        : "warning";

  return (
    <div className="page-grid">
      <div className="kpi-grid">
        <KpiCard title="Revenue" value={currency(kpis.revenue)} detail="Selected period" icon={<CircleDollarSign size={18} />} tone="info" />
        <KpiCard title="Gross Profit" value={currency(kpis.gross_profit)} detail={percent(kpis.gross_margin_pct)} icon={<TrendingUp size={18} />} tone="success" />
        <KpiCard title="Net Income" value={currency(kpis.net_income)} detail={percent(kpis.net_margin_pct)} icon={<Banknote size={18} />} tone={kpis.net_income >= 0 ? "success" : "danger"} />
        <KpiCard title="Net Cash Change" value={currency(kpis.net_cash_change)} detail="Operating + investing + financing" icon={<LineChart size={18} />} tone={kpis.net_cash_change >= 0 ? "success" : "danger"} />
        <KpiCard title="Health Status" value={kpis.overall_health_status} detail="Automated assessment" icon={<Activity size={18} />} tone={healthTone} />
      </div>

      <div className="two-column">
        <Card title="Income Statement Trend" subtitle="Revenue, gross profit, and net income by month.">
          <div className="chart-box">
            <ResponsiveContainer>
              <AreaChart data={monthlyIS}>
                <defs>
                  <linearGradient id="revenueGradient" x1="0" y1="0" x2="0" y2="1">
                    <stop offset="5%" stopColor="currentColor" stopOpacity={0.18} />
                    <stop offset="95%" stopColor="currentColor" stopOpacity={0.01} />
                  </linearGradient>
                </defs>
                <CartesianGrid strokeDasharray="3 3" />
                <XAxis dataKey="period" />
                <YAxis />
                <Tooltip formatter={(value) => currency(Number(value))} />
                <Area type="monotone" dataKey="revenue" stroke="currentColor" fill="url(#revenueGradient)" strokeWidth={2} />
                <Area type="monotone" dataKey="gross_profit" stroke="currentColor" fill="transparent" strokeWidth={2} />
                <Area type="monotone" dataKey="net_income" stroke="currentColor" fill="transparent" strokeWidth={2} />
              </AreaChart>
            </ResponsiveContainer>
          </div>
        </Card>

        <Card title="Department Contribution" subtitle="Profitability and cost-center view.">
          <div className="chart-box">
            <ResponsiveContainer>
              <BarChart data={departmentHealth}>
                <CartesianGrid strokeDasharray="3 3" />
                <XAxis dataKey="department_code" />
                <YAxis />
                <Tooltip formatter={(value) => currency(Number(value))} />
                <Bar dataKey="contribution_profit" fill="currentColor" radius={[8, 8, 0, 0]} />
              </BarChart>
            </ResponsiveContainer>
          </div>
        </Card>
      </div>

      <div className="two-column">
        <Card title="Financial Health Ratios" subtitle="Liquidity, working capital, leverage, and cash risk.">
          <div className="ratio-grid">
            <div><span>Cash & Bank</span><strong>{currency(kpis.cash_and_bank)}</strong></div>
            <div><span>AR</span><strong>{currency(kpis.accounts_receivable)}</strong></div>
            <div><span>AP</span><strong>{currency(kpis.accounts_payable)}</strong></div>
            <div><span>Current Ratio</span><strong>{kpis.current_ratio ?? "—"}</strong></div>
            <div><span>Quick Ratio</span><strong>{kpis.quick_ratio ?? "—"}</strong></div>
            <div><span>Debt / Equity</span><strong>{kpis.debt_to_equity ?? "—"}</strong></div>
            <div><span>DSO Days</span><strong>{kpis.dso_days ?? "—"}</strong></div>
            <div><span>DPO Days</span><strong>{kpis.dpo_days ?? "—"}</strong></div>
          </div>
        </Card>

        <Card title="Allocation Exceptions" subtitle="Items requiring accountant review before close.">
          <DataTable
            rows={exceptions}
            columns={[
              { key: "transaction_date", label: "Date" },
              { key: "description", label: "Description" },
              { key: "amount", label: "Amount", align: "right", render: (row) => currency(row.amount as number) },
              { key: "mapped_account_code", label: "Account" },
              { key: "confidence_score", label: "Confidence", align: "right" },
              { key: "review_status", label: "Status", render: (row) => <StatusBadge value={row.review_status as string} /> },
            ]}
          />
        </Card>
      </div>
    </div>
  );
}
