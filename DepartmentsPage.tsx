
import { Card } from "../components/Card";
import { DataTable } from "../components/DataTable";
import { StatusBadge } from "../components/StatusBadge";
import { currency, percent } from "../lib/format";
import type { DepartmentHealthRow } from "../types";

type DepartmentsPageProps = {
  departments: DepartmentHealthRow[];
};

export function DepartmentsPage({ departments }: DepartmentsPageProps) {
  return (
    <div className="page-grid">
      <Card title="Department Health Assessment" subtitle="Revenue, expenses, contribution profit, margin, and status by department.">
        <DataTable
          rows={departments}
          columns={[
            { key: "department_code", label: "Department" },
            { key: "revenue", label: "Revenue", align: "right", render: (row) => currency(row.revenue as number) },
            { key: "cogs", label: "COGS", align: "right", render: (row) => currency(row.cogs as number) },
            { key: "expenses", label: "Expenses", align: "right", render: (row) => currency(row.expenses as number) },
            { key: "contribution_profit", label: "Contribution", align: "right", render: (row) => currency(row.contribution_profit as number) },
            { key: "contribution_margin_pct", label: "Margin", align: "right", render: (row) => percent(row.contribution_margin_pct as number | null) },
            { key: "department_health_status", label: "Status", render: (row) => <StatusBadge value={row.department_health_status as string} /> },
          ]}
        />
      </Card>
    </div>
  );
}
