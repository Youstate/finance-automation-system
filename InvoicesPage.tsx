
import { Card } from "../components/Card";
import { DataTable } from "../components/DataTable";
import { StatusBadge } from "../components/StatusBadge";
import { currency, date } from "../lib/format";
import type { AgingRow, InvoiceSummary } from "../types";

type InvoicesPageProps = {
  invoices: InvoiceSummary[];
  arAging: AgingRow[];
  apAging: AgingRow[];
};

export function InvoicesPage({ invoices, arAging, apAging }: InvoicesPageProps) {
  return (
    <div className="page-grid">
      <Card title="Invoice Register" subtitle="Customer invoices, payment status, and outstanding balances.">
        <DataTable
          rows={invoices}
          columns={[
            { key: "invoice_no", label: "Invoice" },
            { key: "customer_name", label: "Customer" },
            { key: "invoice_date", label: "Invoice Date", render: (row) => date(row.invoice_date as string) },
            { key: "due_date", label: "Due Date", render: (row) => date(row.due_date as string) },
            { key: "total_amount", label: "Total", align: "right", render: (row) => currency(row.total_amount as number) },
            { key: "paid_amount", label: "Paid", align: "right", render: (row) => currency(row.paid_amount as number) },
            { key: "outstanding_amount", label: "Outstanding", align: "right", render: (row) => currency(row.outstanding_amount as number) },
            { key: "status", label: "Status", render: (row) => <StatusBadge value={row.status as string} /> },
          ]}
        />
      </Card>

      <div className="two-column">
        <Card title="Accounts Receivable Aging" subtitle="Open customer balances by due date.">
          <DataTable
            rows={arAging}
            columns={[
              { key: "invoice_no", label: "Invoice" },
              { key: "customer_code", label: "Customer" },
              { key: "due_date", label: "Due", render: (row) => date(row.due_date as string) },
              { key: "outstanding_amount", label: "Outstanding", align: "right", render: (row) => currency(row.outstanding_amount as number) },
              { key: "days_overdue", label: "Days", align: "right" },
              { key: "aging_bucket", label: "Bucket", render: (row) => <StatusBadge value={row.aging_bucket as string} /> },
            ]}
          />
        </Card>

        <Card title="Accounts Payable Aging" subtitle="Supplier obligations by due date.">
          <DataTable
            rows={apAging}
            columns={[
              { key: "bill_no", label: "Bill" },
              { key: "supplier_code", label: "Supplier" },
              { key: "due_date", label: "Due", render: (row) => date(row.due_date as string) },
              { key: "outstanding_amount", label: "Outstanding", align: "right", render: (row) => currency(row.outstanding_amount as number) },
              { key: "days_overdue", label: "Days", align: "right" },
              { key: "aging_bucket", label: "Bucket", render: (row) => <StatusBadge value={row.aging_bucket as string} /> },
            ]}
          />
        </Card>
      </div>
    </div>
  );
}
