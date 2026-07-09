
import clsx from "clsx";

type StatusBadgeProps = {
  value: string | number | boolean | null | undefined;
  tone?: "success" | "warning" | "danger" | "info" | "neutral";
};

export function StatusBadge({ value, tone }: StatusBadgeProps) {
  const label = value === null || value === undefined ? "—" : String(value);
  const normalized = label.toLowerCase();

  const inferred =
    tone ||
    (normalized.includes("healthy") || normalized.includes("paid") || normalized.includes("approved")
      ? "success"
      : normalized.includes("review") || normalized.includes("current") || normalized.includes("cost")
        ? "warning"
        : normalized.includes("risk") || normalized.includes("overdue") || normalized.includes("critical")
          ? "danger"
          : "neutral");

  return <span className={clsx("status-badge", `status-${inferred}`)}>{label}</span>;
}
