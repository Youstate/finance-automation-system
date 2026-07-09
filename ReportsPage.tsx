
import { Download, FileSpreadsheet, Printer, RefreshCcw } from "lucide-react";
import { Card } from "../components/Card";

type ReportsPageProps = {
  month: string;
  onExport: () => void;
  onAllocate: () => void;
};

export function ReportsPage({ month, onExport, onAllocate }: ReportsPageProps) {
  return (
    <div className="page-grid">
      <Card title="Management Reporting Center" subtitle="Generate accountant-ready and executive-ready outputs.">
        <div className="action-grid">
          <button className="report-action" onClick={onExport}>
            <FileSpreadsheet size={24} />
            <strong>Management Pack</strong>
            <span>Dashboard, statements, AR/AP, inventory, forecast, exceptions.</span>
            <em>{month}</em>
          </button>

          <button className="report-action" onClick={onAllocate}>
            <RefreshCcw size={24} />
            <strong>Run Allocation</strong>
            <span>Refresh automatic revenue and expense classification.</span>
            <em>Accountant review queue</em>
          </button>

          <button className="report-action" onClick={() => window.print()}>
            <Printer size={24} />
            <strong>Print Dashboard</strong>
            <span>Print or save the current browser view as PDF.</span>
            <em>Browser print</em>
          </button>

          <button className="report-action" onClick={onExport}>
            <Download size={24} />
            <strong>Close Pack Export</strong>
            <span>Use after validation checks are clear.</span>
            <em>Month-end close</em>
          </button>
        </div>
      </Card>
    </div>
  );
}
