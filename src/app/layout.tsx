import type { Metadata } from "next";
import localFont from "next/font/local";
import type { ReactNode } from "react";
import "./globals.css";

const vazir = localFont({ src: "../../game/assets/fonts/Vazirmatn.ttf", display: "swap" });

export const metadata: Metadata = {
  title: "افسانه‌های میدان پت — دانلود بازی",
  description: "بازی مبارزه‌ی سه‌بعدی پت‌ها برای اندروید با ۱۰۸ پت و بازی دونفره روی وای‌فای.",
};

export default function RootLayout({ children }: { children: ReactNode }) {
  return (
    <html lang="fa" dir="rtl">
      <body className={`${vazir.className} bg-[#140d2e] text-white antialiased`}>{children}</body>
    </html>
  );
}
