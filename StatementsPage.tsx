
import { Card } from "../components/Card";
import { DataTable } from "../components/DataTable";
import { currency } from "../lib/format";
import type { CashFlowRow, MonthlyIncomeStatementRow, StatementRow } from "../types";

type StatementsPageProps = {
  incomeStatement: StatementRow[];
  balanceSheet: StatementRow[];
  cashFlow: CashFlowRow[];
  monthlyIS: MonthlyIncomeStatementRow[];
};

export function StatementsPage({ incomeStatement, balanceSheet, cashFlow, monthlyIS }: StatementsPageProps) {
  return (
    <div className="page-grid">
      <div className="three-column">
        <Card title="Income Statement" subtitle="Period profit and loss.">
          <DataTable
            rows={incomeStatement}
            searchable={false}
            columns={[
              { key: "line_item", label: "Line Item" },
              { key: "amount", label: "Amount", align: "right", render: (row) => currency(row.amount as number) },
            ]}
          />
        </Card>

        <Card title="Balance Sheet" subtitle="Cumulative position as of selected month.">
          <DataTable
            rows={balanceSheet}
            searchable={false}
            columns={[
              { key: "line_item", label: "Line Item" },
              { key: "amount", label: "Amount", align: "right", render: (row) => currency(row.amount as number) },
            ]}
          />
        </Card>

        <Card title="Cash Flow" subtitle="Cash movements by activity.">
          <DataTable
            rows={cashFlow}
            searchable={false}
            columns={[
              { key: "cash_flow_category", label: "Category" },
              { key: "cash_change", label: "Cash Change", align: "right", render: (row) => currency(row.cash_change as number) },
            ]}
          />
        </Card>
      </div>

      <Card title="Monthly Income Statement Trend" subtitle="Revenue, COGS, expenses, and net income.">
        <DataTable
          rows={monthlyIS}
          columns={[
            { key: "period", label: "Period" },
            { key: "revenue", label: "Revenue", align: "right", render: (row) => currency(row.revenue as number) },
            { key: "cogs", label: "COGS", align: "right", render: (row) => currency(row.cogs as number) },
            { key: "gross_profit", label: "Gross Profit", align: "right", render: (row) => currency(row.gross_profit as number) },
            { key: "expenses", label: "Expenses", align: "right", render: (row) => currency(row.expenses as number) },
            { key: "net_income", label: "Net Income", align: "right", render: (row) => currency(row.net_income as number) },
          ]}
        />
      </Card>
    </div>
  );
}
