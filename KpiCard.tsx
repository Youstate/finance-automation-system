
import { ReactNode } from "react";
import clsx from "clsx";

type KpiCardProps = {
  title: string;
  value: string;
  detail?: string;
  icon?: ReactNode;
  tone?: "default" | "success" | "warning" | "danger" | "info";
};

export function KpiCard({ title, value, detail, icon, tone = "default" }: KpiCardProps) {
  return (
    <div className={clsx("kpi-card", `kpi-${tone}`)}>
      <div className="kpi-top">
        <span>{title}</span>
        {icon && <div className="kpi-icon">{icon}</div>}
      </div>
      <strong>{value}</strong>
      {detail && <small>{detail}</small>}
    </div>
  );
}
