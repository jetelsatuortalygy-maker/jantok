import type { Metadata } from "next";
import localFont from "next/font/local";
import { connection } from "next/server";
import "./globals.css";

const onest = localFont({
  src: "./fonts/Onest-Variable.ttf",
  display: "swap",
  weight: "100 900",
  fallback: [],
  adjustFontFallback: false,
  variable: "--font-onest",
});

export const metadata: Metadata = {
  title: "JANTOK Admin",
  description: "Операционная панель JANTOK Food",
};

export default async function RootLayout({ children }: LayoutProps<"/">) {
  await connection();
  return (
    <html lang="kk" className={onest.variable}>
      <body>{children}</body>
    </html>
  );
}
