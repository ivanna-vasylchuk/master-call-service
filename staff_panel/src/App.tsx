import { useEffect, useState } from "react";
import { api, fmt, setToken } from "./api";

type Me = { id: number; name: string; role: string; email: string };
type Tab = { key: string; title: string; roles: string[] };

const TABS: Tab[] = [
  { key: "requests", title: "Заявки без майстра", roles: ["operator", "admin"] },
  { key: "support", title: "Звернення", roles: ["operator", "admin"] },
  { key: "payments", title: "Платежі", roles: ["operator", "admin"] },
  { key: "applications", title: "Анкети майстрів", roles: ["admin"] },
  { key: "catalog", title: "Каталог і райони", roles: ["admin"] },
  { key: "promo", title: "Промокоди", roles: ["admin"] },
  { key: "users", title: "Користувачі", roles: ["admin"] },
  { key: "audit", title: "Журнал аудиту", roles: ["admin"] },
];

export default function App() {
  const [me, setMe] = useState<Me | null>(null);
  const [tab, setTab] = useState("requests");

  useEffect(() => {
    api<Me>("/api/auth/me").then(setMe).catch(() => setMe(null));
  }, []);

  if (!me) return <Login onLogin={setMe} />;
  if (!["operator", "admin"].includes(me.role))
    return (
      <div className="center">
        <p>Веб-панель призначена для персоналу. Клієнти й майстри користуються мобільним застосунком.</p>
        <button onClick={() => { setToken(""); setMe(null); }}>Вийти</button>
      </div>
    );

  const tabs = TABS.filter((t) => t.roles.includes(me.role));
  return (
    <div className="layout">
      <aside>
        <h1>Сервіс майстрів</h1>
        <p className="muted">{me.name} · {me.role === "admin" ? "адміністратор" : "оператор підтримки"}</p>
        {tabs.map((t) => (
          <button key={t.key} className={tab === t.key ? "nav active" : "nav"} onClick={() => setTab(t.key)}>{t.title}</button>
        ))}
        <button className="nav logout" onClick={() => { setToken(""); setMe(null); }}>Вийти</button>
      </aside>
      <main>
        {tab === "requests" && <Requests />}
        {tab === "support" && <Support />}
        {tab === "payments" && <Payments admin={me.role === "admin"} />}
        {tab === "applications" && <Applications />}
        {tab === "catalog" && <Catalog />}
        {tab === "promo" && <Promo />}
        {tab === "users" && <Users />}
        {tab === "audit" && <Audit />}
      </main>
    </div>
  );
}

function useLoad<T>(path: string): [T | null, () => void, string] {
  const [data, setData] = useState<T | null>(null);
  const [err, setErr] = useState("");
  const load = () => api<T>(path).then((d) => { setData(d); setErr(""); }).catch((e) => setErr(e.message));
  useEffect(() => { load(); }, [path]);
  return [data, load, err];
}

async function act(fn: () => Promise<unknown>, reload: () => void) {
  try { await fn(); reload(); } catch (e) { alert((e as Error).message); }
}

function Login({ onLogin }: { onLogin: (m: Me) => void }) {
  const [email, setEmail] = useState("operator@test.ua");
  const [password, setPassword] = useState("");
  const [code, setCode] = useState("");
  const [err, setErr] = useState("");
  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    try {
      const r = await api<{ token: string; user: Me }>("/api/auth/login", "POST", { email, password, totp_code: code || null });
      setToken(r.token);
      onLogin(r.user);
    } catch (e) { setErr((e as Error).message); }
  };
  return (
    <form className="center card" onSubmit={submit}>
      <h2>Веб-панель персоналу</h2>
      <label>Email<input value={email} onChange={(e) => setEmail(e.target.value)} /></label>
      <label>Пароль<input type="password" value={password} onChange={(e) => setPassword(e.target.value)} /></label>
      <label>Код 2FA<input value={code} onChange={(e) => setCode(e.target.value)} placeholder="6 цифр із застосунку автентифікації" /></label>
      {err && <p className="error">{err}</p>}
      <button className="primary">Увійти</button>
    </form>
  );
}

function Requests() {
  const [reqs, reload, err] = useLoad<any[]>("/api/masters/requests/open");
  const [masters, setMasters] = useState<Record<number, any[]>>({});
  const loadMasters = async (r: any) => {
    const list = await api<any[]>(`/api/masters?category_id=${r.category.id}&district_id=${r.district.id}`);
    setMasters({ ...masters, [r.id]: list });
  };
  return (
    <section>
      <h2>Заявки без майстра</h2>
      <p className="muted">Позначені червоним заявки ніхто не прийняв за 30 хв — їх передав Планувальник фонових задач. Оператор може призначити майстра вручну.</p>
      {err && <p className="error">{err}</p>}
      <table>
        <thead><tr><th>№</th><th>Створено</th><th>Категорія</th><th>Район</th><th>Опис</th><th>Статус</th><th>Призначити</th></tr></thead>
        <tbody>
          {reqs?.map((r) => (
            <tr key={r.id} className={r.escalated_to_operator ? "alert" : ""}>
              <td>{r.id}</td><td>{fmt(r.created_at)}</td><td>{r.category.name}</td><td>{r.district.name}</td>
              <td>{r.description}</td><td>{r.status} · кандидатів: {r.candidates_count}</td>
              <td>
                {!masters[r.id] && <button onClick={() => loadMasters(r)}>Майстри району</button>}
                {masters[r.id] && (masters[r.id].length === 0 ? <span className="muted">немає майстрів</span> :
                  masters[r.id].map((m) => (
                    <button key={m.id} onClick={() => act(() => api(`/api/masters/requests/${r.id}/assign/${m.id}`, "POST"), reload)}>
                      {m.name} ★{m.rating.toFixed(1)}
                    </button>)))}
              </td>
            </tr>
          ))}
        </tbody>
      </table>
      {reqs?.length === 0 && <p className="muted">Відкритих заявок немає.</p>}
    </section>
  );
}

function Support() {
  const [tickets, reload, err] = useLoad<any[]>("/api/support/tickets");
  const [reply, setReply] = useState<Record<number, string>>({});
  return (
    <section>
      <h2>Звернення, скарги й гарантії</h2>
      {err && <p className="error">{err}</p>}
      {tickets?.map((t) => (
        <div key={t.id} className="card">
          <div className="row"><b>№{t.id} · {t.kind}</b><span className={`badge ${t.status === "Закрите" ? "ok" : ""}`}>{t.status}</span></div>
          <p className="muted">{t.user.name} ({t.user.role}) · {fmt(t.created_at)}{t.request_id ? ` · заявка №${t.request_id}` : ""}</p>
          <p>{t.text}</p>
          {t.warranty_decision && <p className="note">Перевірка гарантії: {t.warranty_decision}</p>}
          {t.reply ? <p className="reply">Відповідь: {t.reply}</p> : (
            <div className="row">
              <input placeholder="Відповідь користувачу" value={reply[t.id] || ""} onChange={(e) => setReply({ ...reply, [t.id]: e.target.value })} />
              <button className="primary" onClick={() => act(() => api(`/api/support/tickets/${t.id}/reply`, "POST", { reply: reply[t.id] || "", close: true }), reload)}>Відповісти й закрити</button>
            </div>
          )}
        </div>
      ))}
      {tickets?.length === 0 && <p className="muted">Звернень немає.</p>}
    </section>
  );
}

function Payments({ admin }: { admin: boolean }) {
  const [payments, reload, err] = useLoad<any[]>("/api/payments");
  return (
    <section>
      <h2>Платежі</h2>
      <p className="muted">Оплата через LiqPay; статус змінюється callback'ом або щогодинною звіркою.</p>
      {err && <p className="error">{err}</p>}
      <table>
        <thead><tr><th>№</th><th>Заявка</th><th>Сума</th><th>Знижка</th><th>Комісія</th><th>Статус</th><th>Оплачено</th><th>Виплата майстру</th><th></th></tr></thead>
        <tbody>
          {payments?.map((p) => (
            <tr key={p.id}>
              <td>{p.id}</td><td>№{p.request_id}</td><td>{p.amount} грн</td><td>{p.discount}{p.promo_code ? ` (${p.promo_code})` : ""}</td>
              <td>{p.commission}</td><td>{p.status}</td><td>{fmt(p.paid_at)}</td><td>{p.payout_status}</td>
              <td>
                {p.status === "Оплачено" && <button onClick={() => confirm("Повернути кошти клієнту?") && act(() => api(`/api/payments/${p.id}/refund`, "POST", {}), reload)}>Повернути</button>}
                {admin && p.payout_status === "Очікує виплати" && <button onClick={() => act(() => api(`/api/payments/${p.id}/payout`, "POST"), reload)}>Виплата</button>}
              </td>
            </tr>
          ))}
        </tbody>
      </table>
    </section>
  );
}

function Applications() {
  const [apps, reload, err] = useLoad<any[]>("/api/masters/applications");
  return (
    <section>
      <h2>Анкети майстрів (верифікація)</h2>
      {err && <p className="error">{err}</p>}
      {apps?.map((a) => (
        <div key={a.id} className="card">
          <div className="row"><b>{a.master.name}</b><span className={`badge ${a.status === "Схвалено" ? "ok" : ""}`}>{a.status}</span></div>
          <p className="muted">{a.master.phone} · {fmt(a.created_at)}</p>
          <p>{a.about}</p>
          <p className="muted">Навички: {a.skills.join(", ") || "—"} · Райони: {a.districts.join(", ") || "—"}</p>
          <p>Документи: {a.documents.length ? a.documents.map((d: string, i: number) => <a key={i} href={d} target="_blank" rel="noreferrer">документ {i + 1} </a>) : "—"}</p>
          {a.status === "На розгляді" && (
            <div className="row">
              <button className="primary" onClick={() => act(() => api(`/api/masters/applications/${a.id}/decision`, "POST", { approve: true }), reload)}>Схвалити й верифікувати</button>
              <button onClick={() => { const c = prompt("Причина відмови") || ""; act(() => api(`/api/masters/applications/${a.id}/decision`, "POST", { approve: false, comment: c }), reload); }}>Відхилити</button>
            </div>
          )}
          {a.admin_comment && <p className="note">Коментар: {a.admin_comment}</p>}
        </div>
      ))}
    </section>
  );
}

function Catalog() {
  const [cats, reloadCats] = useLoad<any[]>("/api/admin/categories");
  const [cities, reloadCities] = useLoad<any[]>("/api/admin/cities");
  const [n, setN] = useState({ name: "", min_price: 300, max_price: 1500 });
  const [city, setCity] = useState("");
  const [district, setDistrict] = useState<Record<number, string>>({});
  return (
    <section>
      <h2>Каталог послуг і цін</h2>
      <table>
        <thead><tr><th>Категорія</th><th>Мін., грн</th><th>Макс., грн</th><th>Активна</th><th></th></tr></thead>
        <tbody>
          {cats?.map((c) => <CategoryRow key={c.id} c={c} reload={reloadCats} />)}
          <tr>
            <td><input placeholder="Нова категорія" value={n.name} onChange={(e) => setN({ ...n, name: e.target.value })} /></td>
            <td><input type="number" value={n.min_price} onChange={(e) => setN({ ...n, min_price: +e.target.value })} /></td>
            <td><input type="number" value={n.max_price} onChange={(e) => setN({ ...n, max_price: +e.target.value })} /></td>
            <td></td>
            <td><button className="primary" onClick={() => act(() => api("/api/admin/categories", "POST", { ...n, active: true }), reloadCats)}>Додати</button></td>
          </tr>
        </tbody>
      </table>
      <h2>Міста й райони</h2>
      <p className="muted">Нове місто додається налаштуванням, без зміни коду (АЗВ-8).</p>
      {cities?.map((c) => (
        <div key={c.id} className="card">
          <b>{c.name}</b>
          <p>{c.districts.map((d: any) => d.name).join(", ") || "—"}</p>
          <div className="row">
            <input placeholder="Новий район" value={district[c.id] || ""} onChange={(e) => setDistrict({ ...district, [c.id]: e.target.value })} />
            <button onClick={() => act(() => api(`/api/admin/cities/${c.id}/districts`, "POST", { name: district[c.id] || "" }), reloadCities)}>Додати район</button>
          </div>
        </div>
      ))}
      <div className="row">
        <input placeholder="Нове місто" value={city} onChange={(e) => setCity(e.target.value)} />
        <button className="primary" onClick={() => act(() => api("/api/admin/cities", "POST", { name: city }), reloadCities)}>Додати місто</button>
      </div>
    </section>
  );
}

function CategoryRow({ c, reload }: { c: any; reload: () => void }) {
  const [v, setV] = useState(c);
  return (
    <tr>
      <td><input value={v.name} onChange={(e) => setV({ ...v, name: e.target.value })} /></td>
      <td><input type="number" value={v.min_price} onChange={(e) => setV({ ...v, min_price: +e.target.value })} /></td>
      <td><input type="number" value={v.max_price} onChange={(e) => setV({ ...v, max_price: +e.target.value })} /></td>
      <td><input type="checkbox" checked={v.active} onChange={(e) => setV({ ...v, active: e.target.checked })} /></td>
      <td><button onClick={() => act(() => api(`/api/admin/categories/${c.id}`, "PUT", v), reload)}>Зберегти</button></td>
    </tr>
  );
}

function Promo() {
  const [promos, reload] = useLoad<any[]>("/api/admin/promo-codes");
  const [n, setN] = useState({ code: "", percent: 10 });
  return (
    <section>
      <h2>Акції та промокоди</h2>
      <table>
        <thead><tr><th>Код</th><th>Знижка, %</th><th>Діє до</th><th>Активний</th><th></th></tr></thead>
        <tbody>
          {promos?.map((p) => (
            <tr key={p.id}>
              <td>{p.code}</td><td>{p.percent}</td><td>{fmt(p.valid_until)}</td><td>{p.active ? "так" : "ні"}</td>
              <td><button onClick={() => act(() => api(`/api/admin/promo-codes/${p.id}`, "PUT", { ...p, active: !p.active }), reload)}>{p.active ? "Вимкнути" : "Увімкнути"}</button></td>
            </tr>
          ))}
          <tr>
            <td><input placeholder="КОД" value={n.code} onChange={(e) => setN({ ...n, code: e.target.value })} /></td>
            <td><input type="number" value={n.percent} onChange={(e) => setN({ ...n, percent: +e.target.value })} /></td>
            <td></td><td></td>
            <td><button className="primary" onClick={() => act(() => api("/api/admin/promo-codes", "POST", { ...n, active: true }), reload)}>Додати</button></td>
          </tr>
        </tbody>
      </table>
    </section>
  );
}

function Users() {
  const [users, reload] = useLoad<any[]>("/api/admin/users");
  return (
    <section>
      <h2>Користувачі</h2>
      <table>
        <thead><tr><th>ID</th><th>Ім'я</th><th>Email</th><th>Роль</th><th>Верифікований</th><th>Рейтинг</th><th>Стан</th><th></th></tr></thead>
        <tbody>
          {users?.map((u) => (
            <tr key={u.id} className={u.blocked ? "alert" : ""}>
              <td>{u.id}</td><td>{u.name}</td><td>{u.email}</td><td>{u.role}</td><td>{u.role === "master" ? (u.verified ? "так" : "ні") : "—"}</td>
              <td>{u.role === "master" ? `${u.rating.toFixed(1)} (${u.rating_count})` : "—"}</td>
              <td>{u.blocked ? "заблокований" : "активний"}</td>
              <td>{u.role !== "admin" && <button onClick={() => act(() => api(`/api/admin/users/${u.id}/${u.blocked ? "unblock" : "block"}`, "POST"), reload)}>{u.blocked ? "Розблокувати" : "Заблокувати"}</button>}</td>
            </tr>
          ))}
        </tbody>
      </table>
    </section>
  );
}

function Audit() {
  const [rows, reload] = useLoad<any[]>("/api/admin/audit");
  return (
    <section>
      <div className="row"><h2>Журнал аудиту</h2><button onClick={reload}>Оновити</button></div>
      <p className="muted">Записи лише додаються; їх пишуть сервіси заявок, підбору майстрів і платежів (NFR 7.3).</p>
      <table>
        <thead><tr><th>Час</th><th>Хто</th><th>Дія</th><th>Об'єкт</th><th>Деталі</th></tr></thead>
        <tbody>
          {rows?.map((a) => (
            <tr key={a.id}><td>{fmt(a.at)}</td><td>{a.actor_id ?? "система"}</td><td>{a.action}</td><td>{a.entity} {a.entity_id ?? ""}</td><td className="small">{a.details}</td></tr>
          ))}
        </tbody>
      </table>
    </section>
  );
}
