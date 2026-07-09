
import { Card } from "../components/Card";

export function SettingsPage() {
  const apiBase = import.meta.env.VITE_API_BASE_URL || "/api";
  const useMocks = String(import.meta.env.VITE_USE_MOCKS ?? "true");

  return (
    <div className="page-grid">
      <Card title="Frontend Settings" subtitle="Environment and integration configuration.">
        <div className="settings-list">
          <div>
            <span>API Base URL</span>
            <strong>{apiBase}</strong>
          </div>
          <div>
            <span>Mock Mode</span>
            <strong>{useMocks}</strong>
          </div>
          <div>
            <span>Recommended Backend</span>
            <strong>FastAPI + PostgreSQL</strong>
          </div>
          <div>
            <span>Recommended Auth</span>
            <strong>SSO/JWT with role-based access</strong>
          </div>
        </div>
      </Card>

      <Card title="Production Checklist" subtitle="Before going live.">
        <ul className="checklist">
          <li>Connect `VITE_API_BASE_URL` to backend API.</li>
          <li>Set `VITE_USE_MOCKS=false`.</li>
          <li>Add authentication and user roles.</li>
          <li>Enable HTTPS and secure cookies.</li>
          <li>Restrict export and approval actions by role.</li>
          <li>Confirm all financial reports reconcile to the general ledger.</li>
        </ul>
      </Card>
    </div>
  );
}
