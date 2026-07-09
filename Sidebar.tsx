
import type { ElementType } from "react";
import {
  AlertTriangle,
  BarChart3,
  Boxes,
  ClipboardCheck,
  FileBarChart,
  FileText,
  Gauge,
  Home,
  Receipt,
  Repeat,
  Settings,
  TrendingUp,
} from "lucide-react";
import clsx from "clsx";

export type PageKey =
  | "dashboard"
  | "statements"
  | "transactions"
  | "invoices"
  | "inventory"
  | "forecast"
  | "departments"
  | "controls"
  | "reports"
  | "settings";

type SidebarProps = {
  active: PageKey;
  onChange: (page: PageKey) => void;
};

const items: { key: PageKey; label: string; icon: ElementType }[] = [
  { key: "dashboard", label: "Executive Dashboard", icon: Home },
  { key: "statements", label: "Financial Statements", icon: FileBarChart },
  { key: "transactions", label: "Allocation Review", icon: Repeat },
  { key: "invoices", label: "Invoices & Aging", icon: Receipt },
  { key: "inventory", label: "Inventory", icon: Boxes },
  { key: "forecast", label: "Forecast", icon: TrendingUp },
  { key: "departments", label: "Department Health", icon: BarChart3 },
  { key: "controls", label: "Controls & Validation", icon: ClipboardCheck },
  { key: "reports", label: "Reports & Exports", icon: FileText },
  { key: "settings", label: "Settings", icon: Settings },
];

export function Sidebar({ active, onChange }: SidebarProps) {
  return (
    <aside className="sidebar">
      <div className="brand">
        <div className="brand-mark">
          <Gauge size={22} />
        </div>
        <div>
          <strong>FinanceOS</strong>
          <span>Automation Suite</span>
        </div>
      </div>

      <nav>
        {items.map((item) => {
          const Icon = item.icon;
          return (
            <button
              key={item.key}
              type="button"
              onClick={() => onChange(item.key)}
              className={clsx("nav-item", active === item.key && "nav-active")}
            >
              <Icon size={18} />
              <span>{item.label}</span>
            </button>
          );
        })}
      </nav>

      <div className="sidebar-alert">
        <AlertTriangle size={18} />
        <div>
          <strong>Month-end close</strong>
          <span>1 allocation needs review.</span>
        </div>
      </div>
    </aside>
  );
}
