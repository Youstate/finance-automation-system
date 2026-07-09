
import { CalendarDays, Download, PlayCircle, RefreshCcw } from "lucide-react";

type TopbarProps = {
  month: string;
  userName?: string;
  onLogout?: () => void;
  onMonthChange: (value: string) => void;
  onRunDemo: () => void;
  onAllocate: () => void;
  onExport: () => void;
};

export function Topbar({ month, userName, onLogout, onMonthChange, onRunDemo, onAllocate, onExport }: TopbarProps) {
  return (
    <header className="topbar">
      <div>
        <h1>Automated Finance & Accounting</h1>
        <p>Live operating dashboard, statements, allocation controls, and management reporting.</p>
      </div>

      <div className="topbar-actions">
        <label className="month-picker">
          <CalendarDays size={16} />
          <input type="month" value={month} onChange={(event) => onMonthChange(event.target.value)} />
        </label>
        <button type="button" className="btn secondary" onClick={onRunDemo}>
          <PlayCircle size={16} />
          Demo Data
        </button>
        <button type="button" className="btn secondary" onClick={onAllocate}>
          <RefreshCcw size={16} />
          Allocate
        </button>
        {userName && <span className="user-pill">{userName}</span>}
        {onLogout && (
          <button type="button" className="btn secondary" onClick={onLogout}>
            Sign out
          </button>
        )}
        <button type="button" className="btn primary" onClick={onExport}>
          <Download size={16} />
          Export Pack
        </button>
      </div>
    </header>
  );
}
