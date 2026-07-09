
import { AlertTriangle, CheckCircle2 } from "lucide-react";
import { Card } from "../components/Card";
import { DataTable } from "../components/DataTable";
import { StatusBadge } from "../components/StatusBadge";
import { currency } from "../lib/format";
import type { TransactionAllocation } from "../types";

type TransactionsPageProps = {
  transactions: TransactionAllocation[];
};

export function TransactionsPage({ transactions }: TransactionsPageProps) {
  const exceptions = transactions.filter((x) => x.needs_review === 1 || x.confidence_score < 70);
  const approvedReady = transactions.length - exceptions.length;

  return (
    <div className="page-grid">
      <div className="kpi-grid compact">
        <div className="mini-metric"><span>Total Transactions</span><strong>{transactions.length}</strong></div>
        <div className="mini-metric success"><CheckCircle2 size={18} /><span>Auto-classified</span><strong>{approvedReady}</strong></div>
        <div className="mini-metric warning"><AlertTriangle size={18} /><span>Needs Review</span><strong>{exceptions.length}</strong></div>
      </div>

      <Card title="Allocation Review Queue" subtitle="Accountant-facing transaction classification, confidence, and suspense review.">
        <DataTable
          rows={transactions}
          columns={[
            { key: "transaction_date", label: "Date" },
            { key: "description", label: "Description" },
            { key: "counterparty_name", label: "Counterparty" },
            { key: "amount", label: "Amount", align: "right", render: (row) => currency(row.amount as number) },
            { key: "transaction_direction", label: "Direction", render: (row) => <StatusBadge value={row.transaction_direction as string} /> },
            { key: "mapped_account_code", label: "Account" },
            { key: "mapped_department_code", label: "Department" },
            { key: "allocation_rule_name", label: "Rule" },
            { key: "confidence_score", label: "Confidence", align: "right" },
            { key: "needs_review", label: "Review", render: (row) => <StatusBadge value={(row.needs_review as number) === 1 ? "Needs Review" : "Auto"} /> },
          ]}
        />
      </Card>
    </div>
  );
}
