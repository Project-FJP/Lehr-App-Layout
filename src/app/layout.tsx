import type { Metadata } from "next";
import { DM_Sans, IBM_Plex_Mono, Plus_Jakarta_Sans } from "next/font/google";
import "./globals.css";

const plusJakarta = Plus_Jakarta_Sans({
  subsets: ["latin"],
  weight: ["500", "600", "700"],
  variable: "--font-plus-jakarta",
  display: "swap",
});

const dmSans = DM_Sans({
  subsets: ["latin"],
  weight: ["400", "500", "600"],
  variable: "--font-dm-sans",
  display: "swap",
});

const ibmPlexMono = IBM_Plex_Mono({
  subsets: ["latin"],
  weight: ["400", "500", "600"],
  variable: "--font-ibm-plex-mono",
  display: "swap",
});

export const metadata: Metadata = {
  title: "LernApp — Evidenzbasiertes FSRS-6 Lernen",
  description:
    "Wissenschaftlich fundierte FSRS-6 Lern-App mit ablenkungsfreier Fokus-Zone B, 9 evidenzbasierten Lernspielen und Spanisch-A1–B1-Referenzpaket gemäß SPEC_V4.md.",
  openGraph: {
    title: "LernApp — Evidenzbasiertes FSRS-6 Lernen",
    description:
      "Wissenschaftlich fundierte FSRS-6 Lern-App mit ablenkungsfreier Fokus-Zone B, 9 evidenzbasierten Lernspielen und Spanisch-A1–B1-Referenzpaket gemäß SPEC_V4.md.",
  },
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html
      lang="de"
      className={`${plusJakarta.variable} ${dmSans.variable} ${ibmPlexMono.variable}`}
      suppressHydrationWarning
    >
      <body className="font-sans antialiased bg-[#F8FAFC] text-slate-900 dark:bg-[#0B1120] dark:text-slate-100 selection:bg-blue-100 selection:text-blue-900 dark:selection:bg-blue-900/50 dark:selection:text-blue-100">
        {children}
      </body>
    </html>
  );
}
