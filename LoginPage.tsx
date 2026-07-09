import { FormEvent, useState } from "react";
import { LockKeyhole, Gauge } from "lucide-react";
import { api } from "../lib/api";

type LoginPageProps = {
  onLogin: (user: { email: string; name: string; role: string }) => void;
};

export function LoginPage({ onLogin }: LoginPageProps) {
  const [email, setEmail] = useState("admin@company.com");
  const [password, setPassword] = useState("admin123");
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(false);

  async function submit(event: FormEvent) {
    event.preventDefault();
    setLoading(true);
    setError(null);

    try {
      const result = await api.login(email, password) as {
        access_token: string;
        user: { email: string; name: string; role: string };
      };

      localStorage.setItem("finance_auth_token", result.access_token);
      localStorage.setItem("finance_auth_user", JSON.stringify(result.user));
      onLogin(result.user);
    } catch {
      setError("Invalid sign-in details.");
    } finally {
      setLoading(false);
    }
  }

  return (
    <main className="login-shell">
      <section className="login-card">
        <div className="login-brand">
          <div className="brand-mark">
            <Gauge size={26} />
          </div>
          <div>
            <h1>FinanceOS</h1>
            <p>Automated finance, accounting, reporting, and controls.</p>
          </div>
        </div>

        <form onSubmit={submit} className="login-form">
          <div className="login-title">
            <LockKeyhole size={22} />
            <div>
              <h2>Sign in</h2>
              <p>Use the demo admin account to open the dashboard.</p>
            </div>
          </div>

          <label>
            Email
            <input value={email} onChange={(event) => setEmail(event.target.value)} type="email" autoComplete="email" />
          </label>

          <label>
            Password
            <input value={password} onChange={(event) => setPassword(event.target.value)} type="password" autoComplete="current-password" />
          </label>

          {error && <div className="login-error">{error}</div>}

          <button className="btn primary login-button" type="submit" disabled={loading}>
            {loading ? "Signing in..." : "Sign in"}
          </button>

          <div className="demo-credentials">
            <strong>Demo credentials</strong>
            <span>Email: admin@company.com</span>
            <span>Password: admin123</span>
          </div>
        </form>
      </section>
    </main>
  );
}
