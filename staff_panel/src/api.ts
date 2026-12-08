// Веб-панель персоналу -> Backend API [JSON/HTTPS]
export const API_URL: string = (import.meta.env.VITE_API_URL as string) || "http://localhost:8000";

let token = localStorage.getItem("staff_token") || "";

export function setToken(t: string) {
  token = t;
  if (t) localStorage.setItem("staff_token", t);
  else localStorage.removeItem("staff_token");
}

export async function api<T = any>(path: string, method = "GET", body?: unknown): Promise<T> {
  const res = await fetch(`${API_URL}${path}`, {
    method,
    headers: { "Content-Type": "application/json", ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const data = await res.json().catch(() => ({}));
  if (!res.ok) {
    if (res.status === 401) setToken("");
    throw new Error(typeof data.detail === "string" ? data.detail : `Помилка ${res.status}`);
  }
  return data as T;
}

export const fmt = (iso?: string | null) => (iso ? new Date(iso + (iso.endsWith("Z") ? "" : "Z")).toLocaleString("uk-UA") : "—");
