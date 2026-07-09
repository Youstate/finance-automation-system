
import { AlertCircle, ShieldCheck } from "lucide-react";
import { Card } from "../components/Card";
import { DataTable } from "../components/DataTable";
import { StatusBadge } from "../components/StatusBadge";
import type { ValidationIssue } from "../types";

type ControlsPageProps = {
  issues: ValidationIssue[];
};

export function ControlsPage({ issues }: ControlsPageProps) {
  const openIssues = issues.reduce((sum, issue) => sum + issue.issue_count, 0);

  return (
    <div className="page-grid">
      <div className="kpi-grid compact">
        <div className="mini-metric"><ShieldCheck size={18} /><span>Control Checks</span><strong>{issues.length}</strong></div>
        <div className={`mini-metric ${openIssues > 0 ? "warning" : "success"}`}>
          <AlertCircle size={18} />
          <span>Open Issues</span>
          <strong>{openIssues}</strong>
        </div>
      </div>

      <Card title="Validation & Close Controls" subtitle="Data-quality checks before accountant sign-off and management reporting.">
        <DataTable
          rows={issues}
          columns={[
            { key: "check_name", label: "Control Check" },
            { key: "issue_count", label: "Issues", align: "right" },
            { key: "severity", label: "Severity", render: (row) => <StatusBadge value={row.severity as string} /> },
            { key: "owner_role", label: "Owner" },
            { key: "recommended_action", label: "Recommended Action" },
          ]}
        />
      </Card>
    </div>
  );
}
