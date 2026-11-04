import type { Config } from "tailwindcss";

export default {
  content: [
    "./app/**/*.{ts,tsx}",
    "./components/**/*.{ts,tsx}",
  ],
  theme: {
    extend: {
      fontFamily: {
        sans: ["-apple-system", "BlinkMacSystemFont", "SF Pro Display", "Inter", "sans-serif"],
      },
      colors: {
        glide: {
          blue:   "#007AFF",
          indigo: "#5856D6",
          purple: "#AF52DE",
          bg:     "#0A0A0F",
          card:   "#111118",
          border: "#1C1C28",
        },
      },
      animation: {
        "slide-in": "slideIn 0.6s ease forwards",
        "fade-up":  "fadeUp 0.5s ease forwards",
      },
      keyframes: {
        slideIn: {
          "0%":   { opacity: "0", transform: "translateX(-32px)" },
          "100%": { opacity: "1", transform: "translateX(0)" },
        },
        fadeUp: {
          "0%":   { opacity: "0", transform: "translateY(16px)" },
          "100%": { opacity: "1", transform: "translateY(0)" },
        },
      },
    },
  },
  plugins: [],
} satisfies Config;
