
import {
  CartesianGrid,
  Line,
  LineChart,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from "recharts";
import { Card } from "../components/Card";
import { DataTable } from "../components/DataTable";
import { currency } from "../lib/format";
import type { ForecastRow } from "../types";

type ForecastPageProps = {
  forecast: ForecastRow[];
};

export function ForecastPage({ forecast }: ForecastPageProps) {
  return (
    <div className="page-grid">
      <Card title="24-Month Forecast" subtitle="Driver-based revenue, gross profit, operating expense, and cash outlook.">
        <div className="chart-box large">
          <ResponsiveContainer>
            <LineChart data={forecast}>
              <CartesianGrid strokeDasharray="3 3" />
              <XAxis dataKey="forecast_month" />
              <YAxis />
              <Tooltip formatter={(value) => currency(Number(value))} />
              <Line type="monotone" dataKey="forecast_revenue" stroke="currentColor" strokeWidth={2} dot={false} />
              <Line type="monotone" dataKey="forecast_gross_profit" stroke="currentColor" strokeWidth={2} dot={false} />
              <Line type="monotone" dataKey="forecast_net_cash_after_capex_debt" stroke="currentColor" strokeWidth={2} dot={false} />
            </LineChart>
          </ResponsiveContainer>
        </div>
      </Card>

      <Card title="Forecast Detail" subtitle="Monthly model output.">
        <DataTable
          rows={forecast}
          columns={[
            { key: "forecast_month", label: "Month" },
            { key: "forecast_revenue", label: "Revenue", align: "right", render: (row) => currency(row.forecast_revenue as number) },
            { key: "forecast_cogs", label: "COGS", align: "right", render: (row) => currency(row.forecast_cogs as number) },
            { key: "forecast_gross_profit", label: "Gross Profit", align: "right", render: (row) => currency(row.forecast_gross_profit as number) },
            { key: "forecast_opex", label: "Opex", align: "right", render: (row) => currency(row.forecast_opex as number) },
            { key: "forecast_net_income", label: "Net Income", align: "right", render: (row) => currency(row.forecast_net_income as number) },
            { key: "forecast_net_cash_after_capex_debt", label: "Net Cash", align: "right", render: (row) => currency(row.forecast_net_cash_after_capex_debt as number) },
          ]}
        />
      </Card>
    </div>
  );
}
