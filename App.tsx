import { useState } from "react";
import zipData from "./assets/fanoosban_project.zip?url&inline";
import readme from "../godot/README_FA.md?raw";
import menu from "./assets/shots/small_menu.jpg";
import w1 from "./assets/shots/small_game_w1.jpg";
import w2 from "./assets/shots/small_game_w2.jpg";
import w4 from "./assets/shots/small_game_w4.jpg";
import w6 from "./assets/shots/small_game_w6.jpg";
import w8 from "./assets/shots/small_game_w8.jpg";
import boss from "./assets/shots/small_boss_w7.jpg";
import levels from "./assets/shots/small_levels.jpg";

const SHOTS = [
  [menu, "منوی اصلی"],
  [w1, "جنگل مه‌آلود"],
  [w2, "معبد باستانی"],
  [w4, "سرزمین آتش"],
  [w6, "جنگل تاریک"],
  [w8, "سرزمین شناور"],
  [boss, "باس قلعه‌ی سایه‌ها"],
  [levels, "انتخاب مرحله"],
];

function saveBlob(blob: Blob, name: string) {
  const url = URL.createObjectURL(blob);
  const a = document.createElement("a");
  a.href = url;
  a.download = name;
  document.body.appendChild(a);
  a.click();
  a.remove();
  setTimeout(() => URL.revokeObjectURL(url), 30000);
}

export default function App() {
  const [apkState, setApkState] = useState<"idle" | "loading" | "missing">("idle");
  const [showReadme, setShowReadme] = useState(false);

  const downloadZip = async () => {
    saveBlob(await (await fetch(zipData)).blob(), "fanoosban_godot_project.zip");
  };

  const downloadApk = async () => {
    setApkState("loading");
    try {
      const res = await fetch("./fanoosban.apk");
      const blob = await res.blob();
      const head = new Uint8Array(await blob.slice(0, 2).arrayBuffer());
      if (!res.ok || head[0] !== 0x50 || head[1] !== 0x4b) throw new Error("not an apk");
      saveBlob(new Blob([blob], { type: "application/vnd.android.package-archive" }), "fanoosban.apk");
      setApkState("idle");
    } catch {
      setApkState("missing");
    }
  };

  return (
    <main dir="rtl" lang="fa" className="min-h-screen bg-[#0b0818] text-violet-50" style={{ fontFamily: "Vazirmatn, Tahoma, sans-serif" }}>
      <div className="mx-auto max-w-5xl px-5 py-10">
        <header className="text-center">
          <h1 className="text-5xl font-extrabold text-amber-200">فانوس‌بان: سایه‌ی سپیده</h1>
          <p className="mt-3 text-violet-200">پلتفرمر نینجایی دوبعدی برای اندروید، ساخته‌شده با Godot 4.8 Stable و GDScript</p>
        </header>

        <section className="mt-8 grid gap-4 md:grid-cols-2">
          <button onClick={downloadZip} className="rounded-2xl bg-amber-300 p-6 text-right text-[#1b1030] transition hover:bg-amber-200">
            <span className="block text-2xl font-extrabold">⬇ دانلود پروژه‌ی کامل (ZIP)</span>
            <span className="mt-1 block text-sm">حدود ۱۷ مگابایت: کد، صحنه‌ها، مراحل، گرافیک، صدا و README فارسی</span>
          </button>
          <button onClick={downloadApk} disabled={apkState === "loading"} className="rounded-2xl border-2 border-amber-300/70 bg-violet-950 p-6 text-right transition hover:bg-violet-900 disabled:opacity-60">
            <span className="block text-2xl font-extrabold text-amber-200">{apkState === "loading" ? "در حال دریافت…" : "⬇ دانلود APK اندروید"}</span>
            <span className="mt-1 block text-sm text-violet-200">حدود ۳۹ مگابایت، arm64. امضاشده، اما روی گوشی آزمایش نشده است.</span>
          </button>
        </section>
        {apkState === "missing" && (
          <p role="alert" className="mt-3 rounded-xl bg-rose-950 p-4 text-rose-100">
            فایل APK در این پیش‌نمایش در دسترس نیست (فایل آن در مسیر public/fanoosban.apk پروژه قرار دارد). می‌توانید طبق README از روی ZIP آن را بسازید.
          </p>
        )}

        <section className="mt-10 grid grid-cols-1 gap-3 sm:grid-cols-2">
          {SHOTS.map(([src, label]) => (
            <figure key={label}>
              <img src={src} alt={label} className="w-full rounded-xl border border-violet-800" />
              <figcaption className="mt-1 text-center text-sm text-violet-300">{label}</figcaption>
            </figure>
          ))}
        </section>
        <p className="mt-2 text-center text-xs text-violet-400">تصویرها از اجرای خود بازی روی رایانه (رندر OpenGL) گرفته شده‌اند.</p>

        <section className="mt-10 grid gap-6 md:grid-cols-2">
          <div className="rounded-2xl bg-violet-950/60 p-5">
            <h2 className="text-xl font-bold text-emerald-300">آزمایش‌شده</h2>
            <ul className="mt-3 list-inside list-disc space-y-1 text-sm leading-7">
              <li>هر ۲۳۰ مرحله با فیزیک خود بازی حل شد</li>
              <li>۶۰ راه‌حل داخل صحنه‌ی واقعی بازی بازپخش و تمام شد</li>
              <li>۱۰ باس، ذخیره‌سازی و لمس چندانگشتی</li>
              <li>اجرای طولانی بدون رشد محسوس حافظه</li>
            </ul>
          </div>
          <div className="rounded-2xl bg-violet-950/60 p-5">
            <h2 className="text-xl font-bold text-rose-300">آزمایش‌نشده و محدودیت‌ها</h2>
            <ul className="mt-3 list-inside list-disc space-y-1 text-sm leading-7">
              <li>روی هیچ دستگاه اندرویدی اجرا نشده؛ ۶۰ فریم تضمین نمی‌شود</li>
              <li>مراحل رویه‌ای ساخته شده‌اند، نه دستی</li>
              <li>گرافیک و موسیقی تولیدی است و هم‌سطح Ninja Arashi 2 نیست</li>
              <li>حس کنترل و سختی باید با بازی واقعی تنظیم شود</li>
            </ul>
          </div>
        </section>

        <section className="mt-8">
          <button onClick={() => setShowReadme(!showReadme)} className="rounded-xl border border-violet-600 px-5 py-2 hover:bg-violet-900">
            {showReadme ? "بستن راهنما" : "نمایش README"}
          </button>
          {showReadme && <pre dir="rtl" className="mt-3 overflow-x-auto whitespace-pre-wrap rounded-xl bg-black/40 p-5 text-sm leading-7">{readme}</pre>}
        </section>
      </div>
    </main>
  );
}
