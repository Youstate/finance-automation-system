
import { Boxes, PackageCheck, PackageX } from "lucide-react";
import { Card } from "../components/Card";
import { DataTable } from "../components/DataTable";
import { StatusBadge } from "../components/StatusBadge";
import { currency, number } from "../lib/format";
import type { InventoryRow } from "../types";

type InventoryPageProps = {
  inventory: InventoryRow[];
};

export function InventoryPage({ inventory }: InventoryPageProps) {
  const reorder = inventory.filter((x) => x.needs_reorder);
  const totalValue = inventory.reduce((sum, row) => sum + row.inventory_value, 0);

  return (
    <div className="page-grid">
      <div className="kpi-grid compact">
        <div className="mini-metric"><Boxes size={18} /><span>SKUs</span><strong>{inventory.length}</strong></div>
        <div className="mini-metric success"><PackageCheck size={18} /><span>Inventory Value</span><strong>{currency(totalValue)}</strong></div>
        <div className="mini-metric warning"><PackageX size={18} /><span>Reorder Alerts</span><strong>{reorder.length}</strong></div>
      </div>

      <Card title="Inventory Valuation" subtitle="On-hand quantity, average cost, value, and reorder logic.">
        <DataTable
          rows={inventory}
          columns={[
            { key: "warehouse_code", label: "Warehouse" },
            { key: "sku", label: "SKU" },
            { key: "product_name", label: "Product" },
            { key: "product_category", label: "Category" },
            { key: "quantity_on_hand", label: "Qty", align: "right", render: (row) => number(row.quantity_on_hand as number, 2) },
            { key: "average_unit_cost", label: "Avg Cost", align: "right", render: (row) => currency(row.average_unit_cost as number) },
            { key: "inventory_value", label: "Value", align: "right", render: (row) => currency(row.inventory_value as number) },
            { key: "reorder_point", label: "Reorder Point", align: "right" },
            { key: "reorder_quantity", label: "Reorder Qty", align: "right" },
            { key: "needs_reorder", label: "Status", render: (row) => <StatusBadge value={(row.needs_reorder as boolean) ? "Reorder" : "OK"} /> },
          ]}
        />
      </Card>
    </div>
  );
}
