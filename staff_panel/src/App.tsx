// Веб-панель персоналу [React, TypeScript, shadcn/ui]: оператор підтримки й адміністратор.
import { useEffect, useState, type ReactNode } from "react";
import {
  ClipboardList, Headset, CreditCard, BadgeCheck, LayoutGrid, Percent, Users as UsersIcon, ScrollText,
  LogOut, RefreshCw, Settings, ShieldCheck, AlertTriangle, MapPin, Plus, FileText, Inbox, RotateCcw,
} from "lucide-react";
import { toast } from "sonner";
import { api, fmt, setToken } from "./api";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Badge, type BadgeProps } from "@/components/ui/badge";
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from "@/components/ui/table";
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { Textarea } from "@/components/ui/textarea";
import { Switch } from "@/components/ui/switch";
import { Skeleton } from "@/components/ui/skeleton";
import { cn } from "@/lib/utils";
import { DEMO_STAFF, totp } from "@/lib/totp";

type Me = { id: number; name: string; role: string; email: string };
type Tab = { key: string; title: string; hint: string; roles: string[]; icon: typeof Inbox };

const TABS: Tab[] = [
  { key: "requests", title: "Заявки без майстра", hint: "Заявки, які ще не мають виконавця. Червоні — ніхто не прийняв за 30 хв.", roles: ["operator", "admin"], icon: ClipboardList },
  { key: "support", title: "Звернення", hint: "Питання, скарги й гарантійні звернення клієнтів і майстрів.", roles: ["operator", "admin"], icon: Headset },
  { key: "payments", title: "Платежі", hint: "Оплати через LiqPay, комісія сервісу, повернення й виплати майстрам.", roles: ["operator", "admin"], icon: CreditCard },
  { key: "applications", title: "Анкети майстрів", hint: "Верифікація майстрів: документи, навички й райони.", roles: ["admin"], icon: BadgeCheck },
  { key: "catalog", title: "Каталог і райони", hint: "Категорії послуг, діапазони цін, міста й райони обслуговування.", roles: ["admin"], icon: LayoutGrid },
  { key: "promo", title: "Промокоди", hint: "Акції та знижки, які клієнт вводить під час оплати.", roles: ["admin"], icon: Percent },
  { key: "users", title: "Користувачі", hint: "Клієнти, майстри й персонал. Блокування облікових записів.", roles: ["admin"], icon: UsersIcon },
  { key: "audit", title: "Журнал аудиту", hint: "Записи лише додаються; їх пишуть сервіси заявок, підбору майстрів і платежів.", roles: ["admin"], icon: ScrollText },
];

export default function App() {
  const [me, setMe] = useState<Me | null>(null);
  const [checked, setChecked] = useState(false);
  const [tab, setTab] = useState("requests");

  useEffect(() => {
    api<Me>("/api/auth/me").then(setMe).catch(() => setMe(null)).finally(() => setChecked(true));
  }, []);

  const logout = () => { setToken(""); setMe(null); };

  if (!checked) return <div className="grid min-h-screen place-items-center"><Settings className="h-12 w-12 animate-spin text-primary" /></div>;
  if (!me) return <Login onLogin={setMe} />;
  if (!["operator", "admin"].includes(me.role))
    return (
      <div className="grid min-h-screen place-items-center p-6">
        <Card className="max-w-md">
          <CardHeader>
            <CardTitle>Панель лише для персоналу</CardTitle>
            <CardDescription>Клієнти й майстри користуються мобільним застосунком.</CardDescription>
          </CardHeader>
          <CardContent><Button onClick={logout}>Вийти</Button></CardContent>
        </Card>
      </div>
    );

  const tabs = TABS.filter((t) => t.roles.includes(me.role));
  const current = tabs.find((t) => t.key === tab) ?? tabs[0];
  return (
    <div className="grid min-h-screen grid-cols-[260px_1fr]">
      <aside className="sticky top-0 flex h-screen flex-col gap-1 bg-sidebar px-4 py-6 text-sidebar-foreground">
        <div className="mb-6 flex items-center gap-3 px-2">
          <div className="grid h-11 w-11 place-items-center rounded-xl bg-white/10"><Settings className="h-7 w-7 text-primary" /></div>
          <div>
            <div className="text-base font-bold leading-tight">Сервіс майстрів</div>
            <div className="text-xs font-semibold text-sidebar-muted">Веб-панель персоналу</div>
          </div>
        </div>
        {tabs.map((t) => (
          <button
            key={t.key}
            onClick={() => setTab(t.key)}
            className={cn(
              "flex items-center gap-3 rounded-xl px-3 py-2.5 text-left text-sm font-semibold transition-colors",
              t.key === current.key ? "bg-white/10 text-white" : "text-sidebar-muted hover:bg-white/5 hover:text-white",
            )}
          >
            <t.icon className={cn("h-[18px] w-[18px]", t.key === current.key && "text-primary")} />
            {t.title}
          </button>
        ))}
        <div className="mt-auto rounded-2xl bg-white/5 p-3">
          <div className="flex items-center gap-3">
            <div className="grid h-10 w-10 place-items-center rounded-full bg-secondary text-sm font-bold text-foreground">{initials(me.name)}</div>
            <div className="min-w-0">
              <div className="truncate text-sm font-bold">{me.name}</div>
              <div className="text-xs text-sidebar-muted">{me.role === "admin" ? "Адміністратор" : "Оператор підтримки"}</div>
            </div>
          </div>
          <Button variant="ghost" size="sm" className="mt-3 w-full justify-start text-sidebar-muted hover:bg-white/10 hover:text-white" onClick={logout}>
            <LogOut /> Вийти
          </Button>
        </div>
      </aside>
      <main className="min-w-0 px-10 py-8">
        {current.key === "requests" && <Requests tab={current} />}
        {current.key === "support" && <Support tab={current} />}
        {current.key === "payments" && <Payments tab={current} admin={me.role === "admin"} />}
        {current.key === "applications" && <Applications tab={current} />}
        {current.key === "catalog" && <Catalog tab={current} />}
        {current.key === "promo" && <Promo tab={current} />}
        {current.key === "users" && <Users tab={current} />}
        {current.key === "audit" && <Audit tab={current} />}
      </main>
    </div>
  );
}

// ---------- спільне ----------

const initials = (name: string) => name.split(/\s+/).filter(Boolean).slice(0, 2).map((p) => p[0]).join("").toUpperCase();
const money = (v: number | null | undefined) => (v == null ? "—" : `${Math.round(v * 100) / 100} грн`);

function useLoad<T>(path: string): [T | null, () => void, string] {
  const [data, setData] = useState<T | null>(null);
  const [err, setErr] = useState("");
  const load = () => api<T>(path).then((d) => { setData(d); setErr(""); }).catch((e) => setErr(e.message));
  useEffect(() => { load(); }, [path]);
  return [data, load, err];
}

async function act(fn: () => Promise<unknown>, reload: () => void, done?: string) {
  try {
    await fn();
    if (done) toast.success(done);
    reload();
  } catch (e) {
    toast.error((e as Error).message);
  }
}

function Page({ tab, onReload, actions, children }: { tab: Tab; onReload?: () => void; actions?: ReactNode; children: ReactNode }) {
  return (
    <div className="mx-auto max-w-6xl">
      <div className="mb-6 flex items-start justify-between gap-4">
        <div>
          <h1 className="flex items-center gap-3 text-2xl font-bold"><tab.icon className="h-6 w-6 text-primary" />{tab.title}</h1>
          <p className="mt-1 max-w-2xl text-sm text-muted-foreground">{tab.hint}</p>
        </div>
        <div className="flex gap-2">
          {actions}
          {onReload && <Button variant="outline" size="sm" onClick={onReload}><RefreshCw /> Оновити</Button>}
        </div>
      </div>
      {children}
    </div>
  );
}

function ErrorBox({ text }: { text: string }) {
  if (!text) return null;
  return (
    <div className="mb-4 flex items-center gap-2 rounded-xl bg-[#FDEEEE] px-4 py-3 text-sm font-semibold text-destructive">
      <AlertTriangle className="h-4 w-4" /> {text}
    </div>
  );
}

function Empty({ text }: { text: string }) {
  return (
    <div className="flex flex-col items-center gap-3 py-14 text-center text-muted-foreground">
      <div className="grid h-14 w-14 place-items-center rounded-full bg-muted"><Inbox className="h-6 w-6 text-foreground" /></div>
      <p className="text-sm font-semibold">{text}</p>
    </div>
  );
}

function Loading() {
  return <div className="space-y-3 p-5">{[0, 1, 2].map((i) => <Skeleton key={i} className="h-10 w-full" />)}</div>;
}

function statusVariant(s: string): BadgeProps["variant"] {
  if (["Оплачено", "Схвалено", "Закрите", "Виплачено", "активний"].includes(s)) return "success";
  if (["Майстра обрано", "Очікує виплати", "Очікує переказу", "На розгляді", "Очікується"].includes(s)) return "warning";
  if (["Виконано"].includes(s)) return "info";
  if (["Скасовано", "Відхилено", "Повернено", "Помилка", "заблокований"].includes(s)) return "muted";
  return "default";
}

// Назви статусів заявки як у use-case’ах ПР 2: «Майстра обрано» показуємо як «Підтверджена»
const STATUS_LABEL: Record<string, string> = { "Майстра обрано": "Підтверджена" };

function Status({ s }: { s: string }) {
  return <Badge variant={statusVariant(s)}>{STATUS_LABEL[s] ?? s}</Badge>;
}

/** Діалог для введення тексту (замість prompt/confirm браузера). */
function useAsk() {
  const [state, setState] = useState<{ title: string; text?: string; field?: string; ok: string; danger?: boolean; resolve: (v: string | null) => void } | null>(null);
  const [value, setValue] = useState("");
  const ask = (o: { title: string; text?: string; field?: string; ok: string; danger?: boolean }) =>
    new Promise<string | null>((resolve) => { setValue(""); setState({ ...o, resolve }); });
  const close = (v: string | null) => { state?.resolve(v); setState(null); };
  const dialog = (
    <Dialog open={!!state} onOpenChange={(o) => !o && close(null)}>
      <DialogContent>
        <DialogHeader>
          <DialogTitle>{state?.title}</DialogTitle>
          {state?.text && <DialogDescription>{state.text}</DialogDescription>}
        </DialogHeader>
        {state?.field && (
          <div className="grid gap-2">
            <Label htmlFor="ask">{state.field}</Label>
            <Textarea id="ask" value={value} onChange={(e) => setValue(e.target.value)} autoFocus />
          </div>
        )}
        <DialogFooter>
          <Button variant="outline" onClick={() => close(null)}>Скасувати</Button>
          <Button variant={state?.danger ? "destructive" : "default"} onClick={() => close(value)}>{state?.ok}</Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
  return { ask, dialog };
}

// ---------- Вхід з 2FA ----------

function Login({ onLogin }: { onLogin: (m: Me) => void }) {
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [code, setCode] = useState("");
  const [err, setErr] = useState("");
  const [busy, setBusy] = useState(false);
  const login = async (em: string, pw: string, c: string) => {
    setBusy(true);
    setErr("");
    try {
      const r = await api<{ token: string; user: Me }>("/api/auth/login", "POST", { email: em, password: pw, totp_code: c || null });
      setToken(r.token);
      onLogin(r.user);
    } catch (e) {
      setErr((e as Error).message);
    } finally {
      setBusy(false);
    }
  };
  const submit = (e: React.FormEvent) => { e.preventDefault(); login(email, password, code); };
  const demo = async (d: (typeof DEMO_STAFF)[number]) => {
    const c = await totp(d.secret);
    setEmail(d.email); setPassword(d.password); setCode(c);
    await login(d.email, d.password, c);
  };
  return (
    <div className="grid min-h-screen lg:grid-cols-2">
      <div className="relative hidden overflow-hidden bg-sidebar p-12 text-white lg:flex lg:flex-col lg:justify-between">
        <Settings className="absolute -right-24 -top-24 h-80 w-80 animate-[spin_40s_linear_infinite] text-primary" />
        <div className="flex items-center gap-3 text-lg font-bold"><Settings className="h-7 w-7 text-primary" /> Сервіс виклику побутових майстрів</div>
        <div>
          <h1 className="text-4xl font-bold leading-tight">Веб-панель<br />персоналу</h1>
          <p className="mt-4 max-w-md text-sidebar-muted">Призначення майстрів, звернення, платежі, верифікація майстрів, каталог послуг і журнал аудиту.</p>
        </div>
        <div className="flex gap-6 text-sm font-semibold text-sidebar-muted">
          <span className="flex items-center gap-2"><ShieldCheck className="h-4 w-4" /> Вхід з 2FA</span>
          <span className="flex items-center gap-2"><ScrollText className="h-4 w-4" /> Журнал дій</span>
        </div>
      </div>
      <div className="grid place-items-center p-6">
        <Card className="w-full max-w-sm border-0 bg-transparent">
          <CardHeader className="px-0">
            <CardTitle className="text-2xl">Вхід</CardTitle>
            <CardDescription>Оператор підтримки або адміністратор. Потрібен код з Google Authenticator.</CardDescription>
          </CardHeader>
          <CardContent className="px-0">
            <form onSubmit={submit} className="grid gap-4">
              <div className="grid gap-2"><Label htmlFor="email">Email</Label><Input id="email" value={email} onChange={(e) => setEmail(e.target.value)} /></div>
              <div className="grid gap-2"><Label htmlFor="password">Пароль</Label><Input id="password" type="password" value={password} onChange={(e) => setPassword(e.target.value)} /></div>
              <div className="grid gap-2">
                <Label htmlFor="code">Код 2FA</Label>
                <Input id="code" inputMode="numeric" maxLength={6} className="tracking-[0.4em]" value={code} onChange={(e) => setCode(e.target.value.replace(/\D/g, ""))} placeholder="000000" />
              </div>
              {err && <ErrorBox text={err} />}
              <Button type="submit" size="lg" disabled={busy}>{busy ? "Входимо…" : "Увійти"}</Button>
              <div className="mt-2 grid gap-2 rounded-2xl bg-muted/60 p-4">
                <p className="text-center text-xs font-semibold text-muted-foreground">Демо-вхід в один клік: пароль і код 2FA підставляються з тестових акаунтів</p>
                <div className="grid grid-cols-2 gap-2">
                  {DEMO_STAFF.map((d) => (
                    <Button key={d.email} type="button" variant="outline" disabled={busy} onClick={() => demo(d)}>
                      <ShieldCheck /> {d.label}
                    </Button>
                  ))}
                </div>
              </div>
            </form>
          </CardContent>
        </Card>
      </div>
    </div>
  );
}

// ---------- Розділи ----------

function Requests({ tab }: { tab: Tab }) {
  const [reqs, reload, err] = useLoad<any[]>("/api/masters/requests/open");
  const [masters, setMasters] = useState<Record<number, any[]>>({});
  const loadMasters = async (r: any) => {
    try {
      const list = await api<any[]>(`/api/masters?category_id=${r.category.id}&district_id=${r.district.id}`);
      setMasters((m) => ({ ...m, [r.id]: list }));
    } catch (e) { toast.error((e as Error).message); }
  };
  return (
    <Page tab={tab} onReload={reload}>
      <ErrorBox text={err} />
      <Card>
        {!reqs ? <Loading /> : reqs.length === 0 ? <Empty text="Відкритих заявок немає." /> : (
          <Table>
            <TableHeader><TableRow><TableHead>№</TableHead><TableHead>Створено</TableHead><TableHead>Категорія · район</TableHead><TableHead>Опис</TableHead><TableHead>Статус</TableHead><TableHead>Призначити майстра</TableHead></TableRow></TableHeader>
            <TableBody>
              {reqs.map((r) => (
                <TableRow key={r.id} className={r.escalated_to_operator ? "bg-[#FDEEEE]/60 hover:bg-[#FDEEEE]" : ""}>
                  <TableCell className="font-bold">
                    <div className="flex items-center gap-1.5">{r.escalated_to_operator && <AlertTriangle className="h-4 w-4 text-destructive" />}{r.id}</div>
                  </TableCell>
                  <TableCell className="whitespace-nowrap text-muted-foreground">{fmt(r.created_at)}</TableCell>
                  <TableCell><div className="font-bold">{r.category.name}</div><div className="flex items-center gap-1 text-xs text-muted-foreground"><MapPin className="h-3 w-3" />{r.district.name}</div></TableCell>
                  <TableCell className="max-w-xs text-muted-foreground">{r.description}</TableCell>
                  <TableCell><Status s={r.status} /><div className="mt-1 text-xs text-muted-foreground">кандидатів: {r.candidates_count}</div></TableCell>
                  <TableCell>
                    {!masters[r.id] && <Button size="sm" variant="outline" onClick={() => loadMasters(r)}>Майстри району</Button>}
                    {masters[r.id] && (masters[r.id].length === 0 ? <span className="text-xs text-muted-foreground">немає майстрів</span> : (
                      <div className="flex flex-wrap gap-1.5">
                        {masters[r.id].map((m) => (
                          <Button key={m.id} size="sm" onClick={() => act(() => api(`/api/masters/requests/${r.id}/assign/${m.id}`, "POST"), reload, `Майстра ${m.name} призначено`)}>
                            {m.name} ★{m.rating.toFixed(1)}
                          </Button>
                        ))}
                      </div>
                    ))}
                  </TableCell>
                </TableRow>
              ))}
            </TableBody>
          </Table>
        )}
      </Card>
    </Page>
  );
}

function Support({ tab }: { tab: Tab }) {
  const [tickets, reload, err] = useLoad<any[]>("/api/support/tickets");
  const [reply, setReply] = useState<Record<number, string>>({});
  return (
    <Page tab={tab} onReload={reload}>
      <ErrorBox text={err} />
      {!tickets ? <Card><Loading /></Card> : tickets.length === 0 ? <Card><Empty text="Звернень немає." /></Card> : (
        <div className="grid gap-4 xl:grid-cols-2">
          {tickets.map((t) => (
            <Card key={t.id}>
              <CardHeader className="pb-3">
                <div className="flex items-center justify-between gap-2">
                  <CardTitle className="text-base">№{t.id} · {t.kind}</CardTitle>
                  <Status s={t.status} />
                </div>
                <CardDescription>{t.user.name} · {t.user.role === "master" ? "майстер" : "клієнт"} · {fmt(t.created_at)}{t.request_id ? ` · заявка №${t.request_id}` : ""}</CardDescription>
              </CardHeader>
              <CardContent className="grid gap-3">
                <p className="text-sm">{t.text}</p>
                {t.warranty_decision && <div className="rounded-xl bg-accent px-3 py-2 text-sm font-semibold">Перевірка гарантії: {t.warranty_decision}</div>}
                {t.reply ? <p className="text-sm text-muted-foreground">Відповідь: {t.reply}</p> : (
                  <div className="flex gap-2">
                    <Input placeholder="Відповідь користувачу" value={reply[t.id] || ""} onChange={(e) => setReply({ ...reply, [t.id]: e.target.value })} />
                    <Button onClick={() => act(() => api(`/api/support/tickets/${t.id}/reply`, "POST", { reply: reply[t.id] || "", close: true }), reload, "Відповідь надіслано")}>Відповісти</Button>
                  </div>
                )}
              </CardContent>
            </Card>
          ))}
        </div>
      )}
    </Page>
  );
}

function Payments({ tab, admin }: { tab: Tab; admin: boolean }) {
  const [payments, reload, err] = useLoad<any[]>("/api/payments");
  const { ask, dialog } = useAsk();
  const paid = (payments ?? []).filter((p) => p.status === "Оплачено");
  const total = paid.reduce((s, p) => s + p.amount, 0);
  const commission = paid.reduce((s, p) => s + p.commission, 0);
  return (
    <Page tab={tab} onReload={reload}>
      {dialog}
      <ErrorBox text={err} />
      <div className="mb-4 grid gap-4 md:grid-cols-3">
        {[["Оплачених платежів", `${paid.length}`], ["Сума оплат", money(total)], ["Комісія сервісу", money(commission)]].map(([k, v]) => (
          <Card key={k}><CardHeader className="pb-2"><CardDescription>{k}</CardDescription><CardTitle className="text-2xl">{v}</CardTitle></CardHeader></Card>
        ))}
      </div>
      <Card>
        {!payments ? <Loading /> : payments.length === 0 ? <Empty text="Платежів ще немає." /> : (
          <Table>
            <TableHeader><TableRow><TableHead>№</TableHead><TableHead>Заявка</TableHead><TableHead>Сума</TableHead><TableHead>Знижка</TableHead><TableHead>Комісія</TableHead><TableHead>Статус</TableHead><TableHead>Оплачено</TableHead><TableHead>Виплата</TableHead><TableHead /></TableRow></TableHeader>
            <TableBody>
              {payments.map((p) => (
                <TableRow key={p.id}>
                  <TableCell className="font-bold">{p.id}</TableCell>
                  <TableCell>№{p.request_id}</TableCell>
                  <TableCell className="font-bold">{money(p.amount)}</TableCell>
                  <TableCell>{p.discount ? `${money(p.discount)}${p.promo_code ? ` · ${p.promo_code}` : ""}` : "—"}</TableCell>
                  <TableCell>{money(p.commission)}</TableCell>
                  <TableCell><Status s={p.status} /></TableCell>
                  <TableCell className="whitespace-nowrap text-muted-foreground">{fmt(p.paid_at)}</TableCell>
                  <TableCell><Status s={p.payout_status} /></TableCell>
                  <TableCell className="text-right">
                    <div className="flex justify-end gap-1.5">
                      {p.status === "Оплачено" && (
                        <Button size="sm" variant="outline" onClick={async () => {
                          const yes = await ask({ title: `Повернути ${money(p.amount)} клієнту?`, text: `Платіж №${p.id}, заявка №${p.request_id}. Повернення проходить через LiqPay.`, ok: "Повернути", danger: true });
                          if (yes !== null) act(() => api(`/api/payments/${p.id}/refund`, "POST", {}), reload, "Кошти повернено");
                        }}>Повернути</Button>
                      )}
                      {admin && p.payout_status === "Очікує виплати" && (
                        <Button size="sm" onClick={() => act(() => api(`/api/payments/${p.id}/payout`, "POST"), reload, "Виплату зафіксовано")}>Виплата</Button>
                      )}
                    </div>
                  </TableCell>
                </TableRow>
              ))}
            </TableBody>
          </Table>
        )}
      </Card>
    </Page>
  );
}

function Applications({ tab }: { tab: Tab }) {
  const [apps, reload, err] = useLoad<any[]>("/api/masters/applications");
  const { ask, dialog } = useAsk();
  return (
    <Page tab={tab} onReload={reload}>
      {dialog}
      <ErrorBox text={err} />
      {!apps ? <Card><Loading /></Card> : apps.length === 0 ? <Card><Empty text="Анкет немає." /></Card> : (
        <div className="grid gap-4 xl:grid-cols-2">
          {apps.map((a) => (
            <Card key={a.id}>
              <CardHeader className="pb-3">
                <div className="flex items-center justify-between gap-2">
                  <div className="flex items-center gap-3">
                    <div className="grid h-11 w-11 place-items-center rounded-full bg-secondary text-sm font-bold">{initials(a.master.name)}</div>
                    <div><CardTitle className="text-base">{a.master.name}</CardTitle><CardDescription>{a.master.phone} · {fmt(a.created_at)}</CardDescription></div>
                  </div>
                  <Status s={a.status} />
                </div>
              </CardHeader>
              <CardContent className="grid gap-3 text-sm">
                <p>{a.about || "—"}</p>
                <div className="flex flex-wrap gap-1.5">
                  {a.skills.map((s: string) => <Badge key={s}>{s}</Badge>)}
                  {a.districts.map((d: string) => <Badge key={d} variant="outline"><MapPin className="mr-1 h-3 w-3" />{d}</Badge>)}
                </div>
                <div className="flex flex-wrap gap-2">
                  {a.documents.length ? a.documents.map((d: string, i: number) => (
                    <Button key={i} asChild size="sm" variant="outline"><a href={d} target="_blank" rel="noreferrer"><FileText /> Документ {i + 1}</a></Button>
                  )) : <span className="text-muted-foreground">Документів немає</span>}
                </div>
                {a.admin_comment && <div className="rounded-xl bg-accent px-3 py-2 font-semibold">Коментар: {a.admin_comment}</div>}
                {a.status === "На розгляді" && (
                  <div className="flex gap-2 pt-1">
                    <Button onClick={() => act(() => api(`/api/masters/applications/${a.id}/decision`, "POST", { approve: true }), reload, "Майстра верифіковано")}><BadgeCheck /> Схвалити</Button>
                    <Button variant="outline" onClick={async () => {
                      const c = await ask({ title: "Відхилити анкету?", text: "Майстер побачить причину у застосунку.", field: "Причина відмови", ok: "Відхилити", danger: true });
                      if (c !== null) act(() => api(`/api/masters/applications/${a.id}/decision`, "POST", { approve: false, comment: c }), reload, "Анкету відхилено");
                    }}>Відхилити</Button>
                  </div>
                )}
              </CardContent>
            </Card>
          ))}
        </div>
      )}
    </Page>
  );
}

function Catalog({ tab }: { tab: Tab }) {
  const [cats, reloadCats] = useLoad<any[]>("/api/admin/categories");
  const [cities, reloadCities] = useLoad<any[]>("/api/admin/cities");
  const [n, setN] = useState({ name: "", min_price: 300, max_price: 1500 });
  const [city, setCity] = useState("");
  const [district, setDistrict] = useState<Record<number, string>>({});
  return (
    <Page tab={tab} onReload={() => { reloadCats(); reloadCities(); }}>
      <Card className="mb-6">
        <CardHeader><CardTitle>Категорії послуг і діапазони цін</CardTitle><CardDescription>Клієнт бачить діапазон до створення заявки; остаточна ціна не може вийти за його межі.</CardDescription></CardHeader>
        {!cats ? <Loading /> : (
          <Table>
            <TableHeader><TableRow><TableHead>Категорія</TableHead><TableHead className="w-36">Мін., грн</TableHead><TableHead className="w-36">Макс., грн</TableHead><TableHead className="w-24">Активна</TableHead><TableHead className="w-32" /></TableRow></TableHeader>
            <TableBody>
              {cats.map((c) => <CategoryRow key={c.id} c={c} reload={reloadCats} />)}
              <TableRow className="bg-accent/40">
                <TableCell><Input placeholder="Нова категорія" value={n.name} onChange={(e) => setN({ ...n, name: e.target.value })} /></TableCell>
                <TableCell><Input type="number" value={n.min_price} onChange={(e) => setN({ ...n, min_price: +e.target.value })} /></TableCell>
                <TableCell><Input type="number" value={n.max_price} onChange={(e) => setN({ ...n, max_price: +e.target.value })} /></TableCell>
                <TableCell />
                <TableCell><Button size="sm" onClick={() => act(() => api("/api/admin/categories", "POST", { ...n, active: true }), reloadCats, "Категорію додано")}><Plus /> Додати</Button></TableCell>
              </TableRow>
            </TableBody>
          </Table>
        )}
      </Card>
      <div className="mb-3 flex items-end justify-between gap-4">
        <div><h2 className="text-lg font-bold">Міста й райони</h2><p className="text-sm text-muted-foreground">Нове місто додається налаштуванням, без зміни коду (АЗВ-8).</p></div>
        <div className="flex gap-2">
          <Input placeholder="Нове місто" value={city} onChange={(e) => setCity(e.target.value)} className="w-56" />
          <Button onClick={() => act(() => api("/api/admin/cities", "POST", { name: city }), reloadCities, "Місто додано")}><Plus /> Місто</Button>
        </div>
      </div>
      <div className="grid gap-4 xl:grid-cols-2">
        {cities?.map((c) => (
          <Card key={c.id}>
            <CardHeader className="pb-3"><CardTitle className="text-base">{c.name}</CardTitle><CardDescription>{c.districts.length} районів</CardDescription></CardHeader>
            <CardContent className="grid gap-3">
              <div className="flex flex-wrap gap-1.5">{c.districts.map((d: any) => <Badge key={d.id} variant="outline">{d.name}</Badge>)}</div>
              <div className="flex gap-2">
                <Input placeholder="Новий район" value={district[c.id] || ""} onChange={(e) => setDistrict({ ...district, [c.id]: e.target.value })} />
                <Button variant="outline" onClick={() => act(() => api(`/api/admin/cities/${c.id}/districts`, "POST", { name: district[c.id] || "" }), reloadCities, "Район додано")}>Додати район</Button>
              </div>
            </CardContent>
          </Card>
        ))}
      </div>
    </Page>
  );
}

function CategoryRow({ c, reload }: { c: any; reload: () => void }) {
  const [v, setV] = useState(c);
  return (
    <TableRow>
      <TableCell><Input value={v.name} onChange={(e) => setV({ ...v, name: e.target.value })} /></TableCell>
      <TableCell><Input type="number" value={v.min_price} onChange={(e) => setV({ ...v, min_price: +e.target.value })} /></TableCell>
      <TableCell><Input type="number" value={v.max_price} onChange={(e) => setV({ ...v, max_price: +e.target.value })} /></TableCell>
      <TableCell><Switch checked={v.active} onCheckedChange={(x) => setV({ ...v, active: x })} /></TableCell>
      <TableCell><Button size="sm" variant="outline" onClick={() => act(() => api(`/api/admin/categories/${c.id}`, "PUT", v), reload, "Збережено")}>Зберегти</Button></TableCell>
    </TableRow>
  );
}

function Promo({ tab }: { tab: Tab }) {
  const [promos, reload] = useLoad<any[]>("/api/admin/promo-codes");
  const [n, setN] = useState({ code: "", percent: 10 });
  return (
    <Page tab={tab} onReload={reload}>
      <Card>
        {!promos ? <Loading /> : (
          <Table>
            <TableHeader><TableRow><TableHead>Код</TableHead><TableHead>Знижка</TableHead><TableHead>Діє до</TableHead><TableHead>Активний</TableHead></TableRow></TableHeader>
            <TableBody>
              {promos.map((p) => (
                <TableRow key={p.id}>
                  <TableCell><span className="rounded-lg bg-secondary px-2.5 py-1 font-bold tracking-wider">{p.code}</span></TableCell>
                  <TableCell className="font-bold">{p.percent}%</TableCell>
                  <TableCell className="text-muted-foreground">{p.valid_until ? fmt(p.valid_until) : "без обмежень"}</TableCell>
                  <TableCell><Switch checked={p.active} onCheckedChange={() => act(() => api(`/api/admin/promo-codes/${p.id}`, "PUT", { ...p, active: !p.active }), reload, p.active ? "Промокод вимкнено" : "Промокод увімкнено")} /></TableCell>
                </TableRow>
              ))}
              <TableRow className="bg-accent/40">
                <TableCell><Input placeholder="КОД" value={n.code} onChange={(e) => setN({ ...n, code: e.target.value.toUpperCase() })} /></TableCell>
                <TableCell><Input type="number" className="w-28" value={n.percent} onChange={(e) => setN({ ...n, percent: +e.target.value })} /></TableCell>
                <TableCell />
                <TableCell><Button size="sm" onClick={() => act(() => api("/api/admin/promo-codes", "POST", { ...n, active: true }), reload, "Промокод додано")}><Plus /> Додати</Button></TableCell>
              </TableRow>
            </TableBody>
          </Table>
        )}
      </Card>
    </Page>
  );
}

const ROLE: Record<string, string> = { client: "клієнт", master: "майстер", operator: "оператор", admin: "адміністратор" };

function Users({ tab }: { tab: Tab }) {
  const [users, reload] = useLoad<any[]>("/api/admin/users");
  const { ask, dialog } = useAsk();
  const reset = async () => {
    const yes = await ask({
      title: "Скинути демо-дані?",
      text: "Видаляться всі заявки, платежі, відгуки, звернення, сповіщення й зареєстровані під час тестування клієнти та майстри. Демо-акаунти повернуться до початкового стану, нова заявка отримає №1024. Каталог, персонал і журнал аудиту лишаться.",
      ok: "Скинути",
      danger: true,
    });
    if (yes === null) return;
    act(async () => {
      const r = await api<{ requests: number; payments: number }>("/api/admin/reset-demo", "POST");
      toast.success(`Готово: видалено заявок ${r.requests}, платежів ${r.payments}`);
    }, reload);
  };
  return (
    <Page tab={tab} onReload={reload} actions={<Button variant="destructive" size="sm" onClick={reset}><RotateCcw /> Скинути демо-дані</Button>}>
      {dialog}
      <Card>
        {!users ? <Loading /> : (
          <Table>
            <TableHeader><TableRow><TableHead>Користувач</TableHead><TableHead>Роль</TableHead><TableHead>Верифікація</TableHead><TableHead>Рейтинг</TableHead><TableHead>Стан</TableHead><TableHead /></TableRow></TableHeader>
            <TableBody>
              {users.map((u) => (
                <TableRow key={u.id} className={u.blocked ? "bg-[#FDEEEE]/50" : ""}>
                  <TableCell>
                    <div className="flex items-center gap-3">
                      <div className="grid h-9 w-9 place-items-center rounded-full bg-secondary text-xs font-bold">{initials(u.name)}</div>
                      <div><div className="font-bold">{u.name}</div><div className="text-xs text-muted-foreground">{u.email}</div></div>
                    </div>
                  </TableCell>
                  <TableCell><Badge variant="outline">{ROLE[u.role] ?? u.role}</Badge></TableCell>
                  <TableCell>{u.role === "master" ? (u.verified ? <Badge variant="success">так</Badge> : <Badge variant="warning">ні</Badge>) : "—"}</TableCell>
                  <TableCell>{u.role === "master" ? `★ ${u.rating.toFixed(1)} (${u.rating_count})` : "—"}</TableCell>
                  <TableCell><Status s={u.blocked ? "заблокований" : "активний"} /></TableCell>
                  <TableCell className="text-right">
                    {u.role !== "admin" && (
                      <Button size="sm" variant={u.blocked ? "outline" : "destructive"} onClick={() => act(() => api(`/api/admin/users/${u.id}/${u.blocked ? "unblock" : "block"}`, "POST"), reload, u.blocked ? "Розблоковано" : "Заблоковано")}>
                        {u.blocked ? "Розблокувати" : "Заблокувати"}
                      </Button>
                    )}
                  </TableCell>
                </TableRow>
              ))}
            </TableBody>
          </Table>
        )}
      </Card>
    </Page>
  );
}

function Audit({ tab }: { tab: Tab }) {
  const [rows, reload] = useLoad<any[]>("/api/admin/audit");
  return (
    <Page tab={tab} onReload={reload}>
      <Card>
        {!rows ? <Loading /> : rows.length === 0 ? <Empty text="Записів ще немає." /> : (
          <Table>
            <TableHeader><TableRow><TableHead>Час</TableHead><TableHead>Хто</TableHead><TableHead>Дія</TableHead><TableHead>Об'єкт</TableHead><TableHead>Деталі</TableHead></TableRow></TableHeader>
            <TableBody>
              {rows.map((a) => (
                <TableRow key={a.id}>
                  <TableCell className="whitespace-nowrap text-muted-foreground">{fmt(a.at)}</TableCell>
                  <TableCell>{a.actor_id ?? <Badge variant="muted">система</Badge>}</TableCell>
                  <TableCell><code className="rounded-md bg-muted px-1.5 py-0.5 text-xs font-bold">{a.action}</code></TableCell>
                  <TableCell>{a.entity} {a.entity_id ?? ""}</TableCell>
                  <TableCell className="max-w-md break-words text-xs text-muted-foreground">{a.details}</TableCell>
                </TableRow>
              ))}
            </TableBody>
          </Table>
        )}
      </Card>
    </Page>
  );
}
