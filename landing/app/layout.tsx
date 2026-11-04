import type { Metadata } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: "Glide — Smart To-Do for Mac",
  description:
    "A swipe away from your tasks. Two-finger right swipe from the left edge reveals your to-do panel — without leaving what you're doing.",
  openGraph: {
    title: "Glide — Smart To-Do for Mac",
    description:
      "A swipe away from your tasks. Two-finger right swipe from the left edge reveals your to-do panel — without leaving what you're doing.",
    url: "https://getglide.app",
    siteName: "Glide",
    locale: "en_US",
    type: "website",
  },
  twitter: {
    card: "summary_large_image",
    title: "Glide — Smart To-Do for Mac",
    description: "A swipe away from your tasks.",
  },
  icons: {
    icon: "/favicon.ico",
    apple: "/apple-touch-icon.png",
  },
};

export default function RootLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return (
    <html lang="en">
      <body>{children}</body>
    </html>
  );
}
