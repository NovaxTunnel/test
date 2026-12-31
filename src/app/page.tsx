/* eslint-disable @next/next/no-img-element */
import { statSync } from "node:fs";
import path from "node:path";
import { db } from "@/db";
import { downloads } from "@/db/schema";

export const dynamic = "force-dynamic";

const fa = (value: number | string) => Number(value).toLocaleString("fa-IR");

function sizeOf(file: string): string {
  try {
    const bytes = statSync(path.join(process.cwd(), "public/downloads", file)).size;
    return bytes > 1_000_000 ? `${fa(Math.round(bytes / 1_048_576))} مگابایت` : `${fa(Math.round(bytes / 1024))} کیلوبایت`;
  } catch {
    return "ناموجود";
  }
}

async function counts(): Promise<Record<string, number>> {
  try {
    const rows = await db.select().from(downloads);
    return Object.fromEntries(rows.map((r) => [r.kind, r.count]));
  } catch {
    return {};
  }
}

const SHOTS = [
  ["battle_volcano", "میدان آتشفشان"],
  ["battle_gardens", "باغ‌های معلق"],
  ["battle_crystal", "دره‌ی بلور"],
  ["battle_castle", "دژ رازها"],
  ["lobby", "اتاق دونفره"],
  ["collection", "مجموعه‌ی پت‌ها"],
  ["detail", "جزئیات و ارتقا"],
  ["multiplayer", "ساخت اتاق و پیوستن"],
];

const FEATURES = [
  ["۱۰۸ پت در ۱۲ تیره", "۱۴ نوع بدن با گوش، شاخ، دم و بال متفاوت؛ صدا، آمار و ترکیب توانایی جداگانه."],
  ["دونفره بدون اینترنت", "ساخت اتاق و پیوستن روی وای‌فای یا هات‌اسپات، با میزبانِ مرجع."],
  ["حریف هوشمند", "چهار سطح سختی؛ جاخالی می‌دهد، فاصله را تنظیم می‌کند و هدف را پیش‌بینی می‌کند."],
  ["۱۲ میدان", "جنگل، یخ، آتشفشان، زیر آب، کیهان و بیشتر، با نور و جو مخصوص."],
  ["حالت‌های متنوع", "تک‌نفره، جام، بقا، غول، تمرین و شش چالش عنصری."],
  ["کاملاً فارسی", "رابط راست‌به‌چپ با فونت وزیرمتن؛ پیشرفت روی خود گوشی ذخیره می‌شود."],
];

export default async function HomePage() {
  const total = await counts();
  return (
    <main className="mx-auto max-w-6xl px-5 py-10">
      <header className="grid items-center gap-8 lg:grid-cols-[1fr_1.25fr]">
        <div>
          <h1 className="text-4xl font-extrabold leading-tight text-amber-300 sm:text-5xl">افسانه‌های میدان پت</h1>
          <p className="mt-4 text-lg leading-9 text-violet-100">
            پت خودت را مستقیم کنترل کن و در میدان‌های سه‌بعدی کارتونی بجنگ؛ تنها در برابر هوش مصنوعی، یا دونفره با دو گوشی اندروید.
          </p>
          <div className="mt-6 flex flex-wrap gap-3">
            <a href="/api/download/apk" className="rounded-2xl bg-pink-500 px-6 py-4 text-lg font-bold shadow-lg hover:bg-pink-400">
              دانلود بازی برای اندروید · {sizeOf("PetArena-testkey.apk")}
            </a>
            <a href="/api/download/source" className="rounded-2xl bg-violet-600 px-6 py-4 text-lg font-bold shadow-lg hover:bg-violet-500">
              کد کامل پروژه (ZIP) · {sizeOf("PetArena-source.zip")}
            </a>
          </div>
          <p className="mt-3 text-sm text-violet-300">
            دانلودها: بازی {fa(total.apk ?? 0)} · کد {fa(total.source ?? 0)}
          </p>
        </div>
        <img src="/shots/battle_underwater.jpg" alt="نبرد در قلمرو زیر آب" className="w-full rounded-3xl border border-violet-500/40 shadow-2xl" />
      </header>

      <section className="mt-10 rounded-3xl border border-amber-400/40 bg-amber-400/10 p-6 leading-8">
        <h2 className="text-xl font-bold text-amber-300">پیش از نصب بدانید</h2>
        <ul className="mt-2 list-inside list-disc text-amber-50">
          <li>این APK با کلید آزمایشی موقت امضا شده است؛ برای انتشار رسمی باید با کلید خودتان دوباره ساخته شود.</li>
          <li>آزمون‌های خودکار گذشته‌اند، ولی بازی هنوز روی گوشی واقعی و دو دستگاه روی وای‌فای آزمایش نشده است.</li>
          <li>پروژه هنوز به گیت‌هاب فرستاده نشده و گردش‌کار آن روی گیت‌هاب اجرا نشده است. این فایل APK در محیط ساخت محلی تولید شده است.</li>
        </ul>
      </section>

      <section className="mt-10 grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
        {FEATURES.map(([title, text]) => (
          <article key={title} className="rounded-3xl bg-white/5 p-6">
            <h3 className="text-lg font-bold text-sky-300">{title}</h3>
            <p className="mt-2 leading-8 text-violet-100">{text}</p>
          </article>
        ))}
      </section>

      <section className="mt-12">
        <h2 className="text-2xl font-bold text-amber-300">تصاویر از خود بازی</h2>
        <div className="mt-4 grid gap-4 md:grid-cols-2">
          {SHOTS.map(([file, title]) => (
            <figure key={file}>
              <img src={`/shots/${file}.jpg`} alt={title} loading="lazy" className="w-full rounded-2xl border border-white/10" />
              <figcaption className="mt-2 text-sm text-violet-300">{title}</figcaption>
            </figure>
          ))}
        </div>
      </section>

      <section className="mt-12">
        <h2 className="text-2xl font-bold text-amber-300">همه‌ی ۱۰۸ پت</h2>
        <div className="mt-4 grid gap-4 md:grid-cols-2">
          <img src="/shots/gallery_0.jpg" alt="پت‌های تیره‌های آتش تا آب" loading="lazy" className="w-full rounded-2xl" />
          <img src="/shots/gallery_1.jpg" alt="پت‌های تیره‌های باد تا راز" loading="lazy" className="w-full rounded-2xl" />
        </div>
      </section>

      <section className="mt-12 grid gap-4 md:grid-cols-3">
        <article className="rounded-3xl bg-white/5 p-6 leading-8">
          <h2 className="text-lg font-bold text-sky-300">نصب</h2>
          <p className="mt-2">فایل را روی گوشی باز کنید و نصب از منابع ناشناس را اجازه دهید. اندروید ۵ به بالا لازم است؛ بازی از Vulkan استفاده می‌کند و در نبود آن به OpenGL ES 3 برمی‌گردد.</p>
        </article>
        <article className="rounded-3xl bg-white/5 p-6 leading-8">
          <h2 className="text-lg font-bold text-sky-300">بازی دونفره</h2>
          <p className="mt-2">
            دو گوشی را به یک وای‌فای یا هات‌اسپات وصل کنید. یکی «ساخت اتاق» را بزند و دیگری کد را وارد کند و «پیوستن به اتاق» را بزند.
          </p>
        </article>
        <article className="rounded-3xl bg-white/5 p-6 leading-8">
          <h2 className="text-lg font-bold text-sky-300">ساخت در گیت‌هاب</h2>
          <p className="mt-2">
            محتوای ZIP را در ریشه‌ی یک مخزن تازه بگذارید و به شاخه‌ی اصلی push کنید. راهنمای کامل و تنظیم کلید امضا در README آمده است.
          </p>
        </article>
      </section>
    </main>
  );
}
