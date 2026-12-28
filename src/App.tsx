import { useState } from "react";
import beach from "../docs/screenshots/beach.jpg";
import cafe from "../docs/screenshots/cafe.jpg";
import dialog from "../docs/screenshots/dialog.jpg";
import downtown from "../docs/screenshots/downtown.jpg";
import drive from "../docs/screenshots/drive.jpg";
import gas from "../docs/screenshots/gas.jpg";
import industrial from "../docs/screenshots/industrial.jpg";
import menu from "../docs/screenshots/menu.jpg";
import night from "../docs/screenshots/night.jpg";
import park from "../docs/screenshots/park.jpg";
import phone from "../docs/screenshots/phone.jpg";
import rain from "../docs/screenshots/rain.jpg";
import shops from "../docs/screenshots/shops.jpg";

const shots = [
  [drive, "رانندگی در مرکز شهر"],
  [shops, "بازار فیروزه و تابلوهای فارسی"],
  [night, "رانندگی در شب"],
  [rain, "باران و جاده‌ی خیس"],
  [dialog, "گفت‌وگوی داستانی در کافه نارنج"],
  [cafe, "فضای داخلی کافه"],
  [beach, "ساحل مروارید هنگام غروب"],
  [park, "بوستان بزرگ"],
  [downtown, "برج‌های مرکز شهر"],
  [gas, "جایگاه سوخت مهر"],
  [industrial, "شهرک صنعتی سپهر"],
  [phone, "نقشه‌ی گوشی همراه"],
  [menu, "منوی اصلی"],
];

const features = [
  ["شهر ساحلی", "حدود یک کیلومتر مربع: مرکز شهر، محله‌های مسکونی، بازار، صنعتی، بوستان، ساحل و فانوس دریایی."],
  ["رانندگی", "خودروی اسپرت، ترافیک با چراغ راهنما، دریفت، لغزندگی در باران، بنزین و تغییر رنگ."],
  ["داستان", "شش مأموریت، مسافرکشی، مسابقه‌ی زمانی، ۳۰ کاشی فیروزه‌ای و هفت دستاورد."],
  ["شخصیت‌ها", "آدمک‌های واقع‌گرایانه با حرکت‌های ضبط‌شده، پلک‌زدن و حرکت دهان."],
  ["جلوه‌ها", "چرخه‌ی شب‌وروز، باران، رعدوبرق، مه، انعکاس آب‌های کف خیابان و چراغ‌های شهر."],
  ["موبایل", "دسته‌ی لمسی، نقشه‌ی کوچک، گوشی همراه، ذخیره‌ی خودکار و چهار سطح گرافیک."],
];

const limits = [
  "این یک برش عمودی قابل بازی است، نه بازی در اندازه‌ی GTA 6؛ معماری تکرارشونده و زمین صاف است.",
  "بازی هنوز روی گوشی واقعی یا شبیه‌ساز اجرا نشده؛ نرخ فریم و حس لمس آزموده نشده‌اند.",
  "گردش‌کار GitHub Actions هنوز روی خود GitHub اجرا نشده است؛ اسکریپت ساخت آن محلی آزموده شده.",
  "فقط کافه داخل قابل ورود دارد و سوار شدن به خودرو انیمیشن ندارد.",
];

export default function App() {
  const [active, setActive] = useState(0);
  return (
    <div className="min-h-screen text-slate-100">
      <header className="relative overflow-hidden">
        <img src={shots[0][0]} alt="" className="absolute inset-0 h-full w-full object-cover opacity-50" />
        <div className="absolute inset-0 bg-gradient-to-t from-[#040a14] via-[#040a14]/60 to-transparent" />
        <div className="relative mx-auto max-w-5xl px-6 pb-14 pt-28 sm:pt-44">
          <h1 className="text-5xl font-black text-amber-300 sm:text-7xl">شهر مهرآوا</h1>
          <p className="mt-4 max-w-xl text-lg leading-8">
            ماجرایی جهان‌باز و کاملاً فارسی در کرانه‌ی دریا، ساخته‌شده با Godot 4 برای اندروید. آرش پس از ده سال به
            خانه برگشته تا فانوس خاموش شهر را دوباره روشن کند.
          </p>
          <div className="mt-8 flex flex-wrap items-center gap-4">
            <a href="./mehrava.apk" download className="rounded-2xl bg-teal-400 px-8 py-4 text-lg font-black text-slate-950 hover:bg-teal-300">
              دانلود APK (حدود ۷۰ مگابایت)
            </a>
            <span className="text-sm text-slate-300">اندروید ۶۴ بیتی (arm64) • نسخه‌ی ۰٫۱</span>
          </div>
          <p className="mt-3 text-sm text-slate-400">
            اگر دکمه کار نکرد، فایل <bdi dir="ltr">public/mehrava.apk</bdi> را از پوشه‌ی پروژه بردارید.
          </p>
        </div>
      </header>

      <main className="mx-auto max-w-5xl space-y-14 px-6 py-10">
        <section>
          <h2 className="mb-4 text-2xl font-black">تصویرهایی از خود بازی</h2>
          <figure>
            <img src={shots[active][0]} alt={shots[active][1]} className="w-full rounded-2xl border border-white/10" />
            <figcaption className="mt-2 text-center text-teal-300">{shots[active][1]}</figcaption>
          </figure>
          <div className="mt-3 grid grid-cols-4 gap-2 sm:grid-cols-7">
            {shots.map(([src, title], i) => (
              <button
                key={title}
                onClick={() => setActive(i)}
                aria-label={title}
                className={`overflow-hidden rounded-lg border-2 ${i === active ? "border-amber-300" : "border-transparent opacity-70"}`}
              >
                <img src={src} alt="" className="aspect-video w-full object-cover" />
              </button>
            ))}
          </div>
          <p className="mt-3 text-xs leading-6 text-slate-400">
            این قاب‌ها هنگام اجرای بازی با رندر Mobile موتور Godot روی لینوکس (کارت گرافیک نرم‌افزاری) گرفته شده‌اند، نه
            روی گوشی.
          </p>
        </section>

        <section className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
          {features.map(([title, text]) => (
            <article key={title} className="rounded-2xl border border-white/10 bg-white/5 p-5">
              <h3 className="text-lg font-black text-teal-300">{title}</h3>
              <p className="mt-2 leading-7 text-slate-300">{text}</p>
            </article>
          ))}
        </section>

        <section className="grid gap-8 md:grid-cols-2">
          <div>
            <h2 className="mb-3 text-2xl font-black">نصب</h2>
            <ol className="list-decimal space-y-2 pr-5 leading-7 text-slate-300">
              <li>فایل APK را دانلود کنید.</li>
              <li>در گوشی اجازه‌ی «نصب برنامه‌های ناشناس» را بدهید.</li>
              <li>فایل را باز و بازی را نصب کنید. گوشی‌های ضعیف‌تر کیفیت «کم» را برگزینند.</li>
            </ol>
          </div>
          <div>
            <h2 className="mb-3 text-2xl font-black">محدودیت‌های شناخته‌شده</h2>
            <ul className="list-disc space-y-2 pr-5 leading-7 text-slate-300">
              {limits.map((l) => (
                <li key={l}>{l}</li>
              ))}
            </ul>
          </div>
        </section>
      </main>

      <footer className="border-t border-white/10 px-6 py-6 text-center text-sm leading-7 text-slate-400">
        شخصیت‌ها: Microsoft Rocketbox (MIT) • بافت‌ها: Poly Haven (CC0) • خودرو: Car Concept از Eric Chadwick / DGG (CC BY 4.0،
        با تغییر) • قلم: وزیرمتن (OFL)
      </footer>
    </div>
  );
}
