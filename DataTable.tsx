import { ReactNode, useMemo, useState } from "react";
import { Search } from "lucide-react";

export type Column<T> = {
  key: keyof T | string;
  label: string;
  render?: (row: T) => ReactNode;
  align?: "left" | "right" | "center";
};

type DataTableProps<T> = {
  columns: Column<T>[];
  rows: T[];
  searchable?: boolean;
  emptyText?: string;
};

function getCellValue<T>(row: T, key: keyof T | string): unknown {
  return (row as Record<string, unknown>)[String(key)];
}

export function DataTable<T>({
  columns,
  rows,
  searchable = true,
  emptyText = "No data available.",
}: DataTableProps<T>) {
  const [query, setQuery] = useState("");

  const filtered = useMemo(() => {
    if (!query.trim()) return rows;
    const q = query.toLowerCase();
    return rows.filter((row) => JSON.stringify(row).toLowerCase().includes(q));
  }, [rows, query]);

  return (
    <div className="table-shell">
      {searchable && (
        <div className="table-toolbar">
          <Search size={16} />
          <input
            placeholder="Search table..."
            value={query}
            onChange={(event) => setQuery(event.target.value)}
          />
          <span>{filtered.length} rows</span>
        </div>
      )}
      <div className="table-scroll">
        <table className="data-table">
          <thead>
            <tr>
              {columns.map((column) => (
                <th key={String(column.key)} className={`align-${column.align || "left"}`}>
                  {column.label}
                </th>
              ))}
            </tr>
          </thead>
          <tbody>
            {filtered.map((row, index) => (
              <tr key={index}>
                {columns.map((column) => (
                  <td key={String(column.key)} className={`align-${column.align || "left"}`}>
                    {column.render ? column.render(row) : String(getCellValue(row, column.key) ?? "—")}
                  </td>
                ))}
              </tr>
            ))}
            {filtered.length === 0 && (
              <tr>
                <td colSpan={columns.length} className="empty-cell">
                  {emptyText}
                </td>
              </tr>
            )}
          </tbody>
        </table>
      </div>
    </div>
  );
}
