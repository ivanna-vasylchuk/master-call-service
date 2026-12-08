// Демо-вхід: код 2FA (TOTP, RFC 6238) для тестових акаунтів персоналу рахується в браузері з тестового секрету.
// Сервер так само перевіряє код (АЗВ-6); у справжній системі секрет є лише в застосунку автентифікації.

function base32ToBytes(input: string): Uint8Array {
  const alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567";
  let bits = 0;
  let value = 0;
  const out: number[] = [];
  for (const ch of input.replace(/=+$/, "").toUpperCase()) {
    value = (value << 5) | alphabet.indexOf(ch);
    bits += 5;
    if (bits >= 8) {
      out.push((value >>> (bits - 8)) & 0xff);
      bits -= 8;
    }
  }
  return new Uint8Array(out);
}

export async function totp(secret: string, step = 30, digits = 6): Promise<string> {
  const counter = Math.floor(Date.now() / 1000 / step);
  const msg = new ArrayBuffer(8);
  const view = new DataView(msg);
  view.setUint32(0, Math.floor(counter / 2 ** 32));
  view.setUint32(4, counter >>> 0);
  const key = await crypto.subtle.importKey("raw", base32ToBytes(secret), { name: "HMAC", hash: "SHA-1" }, false, ["sign"]);
  const h = new Uint8Array(await crypto.subtle.sign("HMAC", key, msg));
  const o = h[h.length - 1] & 0x0f;
  const code = ((h[o] & 0x7f) << 24) | (h[o + 1] << 16) | (h[o + 2] << 8) | h[o + 3];
  return String(code % 10 ** digits).padStart(digits, "0");
}

export const DEMO_STAFF = [
  { label: "Оператор", email: "operator@test.ua", password: "operator123", secret: "KZXW6YTBOJSWG33NNVQXEZLSMFZWK3TF" },
  { label: "Адміністратор", email: "admin@test.ua", password: "admin123", secret: "MFSG22LJNZ2W4ZLSORUW63TFNBXW4ZLT" },
];
