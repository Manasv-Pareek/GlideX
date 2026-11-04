import Link from "next/link";

// ── Feature card data ──────────────────────────────────────────────────────
const features = [
  {
    icon: "✦",
    color: "from-blue-500 to-blue-600",
    title: "Left-Edge Gesture",
    description:
      "Two-finger swipe right from the left edge of your trackpad. Glide's panel appears instantly — no clicks, no context switching.",
  },
  {
    icon: "◈",
    color: "from-purple-500 to-purple-600",
    title: "Smart Task Groups",
    description:
      "Pinned, Overdue, Today, and Upcoming sections update automatically. Glide always shows what matters right now.",
  },
  {
    icon: "⌘",
    color: "from-indigo-500 to-indigo-600",
    title: "Natural Language Input",
    description:
      'Type "Submit report Friday high" and Glide sets the due date, priority, and title — no forms, no tapping.',
  },
  {
    icon: "☁",
    color: "from-cyan-500 to-cyan-600",
    title: "iCloud Sync",
    description:
      "Your tasks live in iCloud. Every Mac you own stays in sync automatically — no account to create.",
  },
  {
    icon: "⏰",
    color: "from-orange-500 to-orange-600",
    title: "Deadline Alerts",
    description:
      "Get notified before tasks are due. Tap "Mark Complete" or "Snooze 1 hour" right from the notification banner.",
  },
  {
    icon: "🔍",
    color: "from-green-500 to-green-600",
    title: "Spotlight + Siri",
    description:
      "Find any task in Spotlight. Add tasks with Siri Shortcuts. Glide integrates where you already work.",
  },
];

// ── Nav ────────────────────────────────────────────────────────────────────
function Nav() {
  return (
    <header className="fixed top-0 inset-x-0 z-50 flex items-center justify-between px-8 py-5 glass">
      <span className="text-lg font-semibold tracking-tight text-white">
        Glide<span className="text-blue-500">.</span>
      </span>
      <nav className="hidden md:flex items-center gap-8 text-sm text-gray-400">
        <Link href="#features" className="hover:text-white transition-colors">Features</Link>
        <Link href="#download" className="hover:text-white transition-colors">Download</Link>
      </nav>
      <Link
        href="#download"
        className="px-4 py-2 rounded-full text-sm font-medium bg-blue-600 hover:bg-blue-500 transition-colors text-white"
      >
        Download Free
      </Link>
    </header>
  );
}

// ── Hero ───────────────────────────────────────────────────────────────────
function Hero() {
  return (
    <section className="relative min-h-screen flex flex-col items-center justify-center pt-24 px-6 text-center overflow-hidden">
      {/* Background glow */}
      <div className="absolute inset-0 -z-10">
        <div className="absolute top-1/3 left-1/2 -translate-x-1/2 -translate-y-1/2 w-[800px] h-[800px] bg-blue-600/10 rounded-full blur-[120px]" />
        <div className="absolute top-1/2 left-1/3 w-[400px] h-[400px] bg-purple-600/8 rounded-full blur-[100px]" />
      </div>

      {/* Badge */}
      <div className="mb-6 inline-flex items-center gap-2 px-4 py-1.5 rounded-full glass text-sm text-gray-300">
        <span className="w-2 h-2 rounded-full bg-green-400 animate-pulse" />
        Now available for macOS 14 Sonoma
      </div>

      {/* Headline */}
      <h1 className="text-6xl md:text-8xl font-bold tracking-tight text-white leading-none mb-6">
        A swipe away<br />
        <span className="gradient-text">from your tasks.</span>
      </h1>

      {/* Subheadline */}
      <p className="max-w-xl text-xl text-gray-400 leading-relaxed mb-10">
        Two-finger right swipe from the left edge reveals your to-do panel
        — without leaving what you&apos;re doing.
      </p>

      {/* CTA buttons */}
      <div id="download" className="flex flex-col sm:flex-row items-center gap-4">
        <a
          href="/releases/Glide-latest.dmg"
          className="group flex items-center gap-3 px-6 py-3.5 rounded-xl bg-blue-600 hover:bg-blue-500 transition-all text-white font-medium text-base shadow-lg shadow-blue-600/20"
        >
          <svg className="w-5 h-5" viewBox="0 0 24 24" fill="currentColor">
            <path d="M12 3a9 9 0 1 0 0 18A9 9 0 0 0 12 3Zm-1 5a1 1 0 1 1 2 0v5.586l1.707-1.707a1 1 0 1 1 1.414 1.414l-3.414 3.414a1 1 0 0 1-1.414 0L8.879 13.293a1 1 0 1 1 1.414-1.414L12 13.586V8Z"/>
          </svg>
          Download for Mac
          <span className="text-blue-200 text-sm">— Free</span>
        </a>
        <p className="text-sm text-gray-500">
          macOS 14+ · Apple Silicon &amp; Intel
        </p>
      </div>
    </section>
  );
}

// ── Panel mockup ───────────────────────────────────────────────────────────
function PanelMockup() {
  return (
    <section className="py-16 flex justify-center px-6">
      <div className="w-72 glass rounded-2xl overflow-hidden shadow-2xl shadow-black/60 animate-fade-up">
        {/* Header */}
        <div className="px-5 pt-5 pb-3 border-b border-white/5">
          <p className="text-xs font-medium text-gray-500 uppercase tracking-widest">Monday</p>
          <p className="text-2xl font-bold text-white mt-0.5">3 tasks left</p>
          {/* Progress ring placeholder */}
          <div className="mt-3 h-1.5 rounded-full bg-white/5">
            <div className="h-full w-1/3 rounded-full bg-gradient-to-r from-blue-500 to-purple-500" />
          </div>
        </div>

        {/* Task group: Today */}
        <div className="px-5 py-3">
          <p className="text-[10px] font-semibold text-blue-400 uppercase tracking-widest mb-2">Today</p>
          {[
            { done: true,  title: "Review design mockups" },
            { done: false, title: "Submit quarterly report" },
            { done: false, title: "Call dentist ⚑" },
          ].map((t) => (
            <div key={t.title} className="flex items-center gap-3 py-2">
              <div className={`w-5 h-5 rounded-full border-2 flex-shrink-0 flex items-center justify-center
                ${t.done ? "border-blue-500 bg-blue-500" : "border-white/20"}`}>
                {t.done && (
                  <svg className="w-3 h-3 text-white" viewBox="0 0 12 12" fill="none">
                    <path d="M2 6l3 3 5-5" stroke="currentColor" strokeWidth="1.5" strokeLinecap="round" strokeLinejoin="round"/>
                  </svg>
                )}
              </div>
              <span className={`text-sm ${t.done ? "line-through text-gray-600" : "text-gray-200"}`}>
                {t.title}
              </span>
            </div>
          ))}
        </div>

        {/* Quick add */}
        <div className="px-5 py-3 border-t border-white/5">
          <div className="flex items-center gap-2 text-sm text-gray-600">
            <svg className="w-4 h-4 text-blue-500" viewBox="0 0 24 24" fill="currentColor">
              <path d="M12 2a10 10 0 1 0 0 20A10 10 0 0 0 12 2Zm5 11h-4v4h-2v-4H7v-2h4V7h2v4h4v2Z"/>
            </svg>
            Add a task…
          </div>
        </div>
      </div>
    </section>
  );
}

// ── Features ───────────────────────────────────────────────────────────────
function Features() {
  return (
    <section id="features" className="py-24 px-6 max-w-6xl mx-auto">
      <div className="text-center mb-16">
        <h2 className="text-4xl md:text-5xl font-bold text-white mb-4">
          Built for how Mac users actually work
        </h2>
        <p className="text-gray-400 text-lg max-w-xl mx-auto">
          No subscriptions. No sign-in. Just a fast, focused app that stays out of your way.
        </p>
      </div>

      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-5">
        {features.map((f) => (
          <div key={f.title} className="glass rounded-2xl p-6 hover:border-white/16 transition-colors">
            <div className={`w-10 h-10 rounded-xl bg-gradient-to-br ${f.color} flex items-center justify-center text-white text-lg mb-4`}>
              {f.icon}
            </div>
            <h3 className="text-white font-semibold text-lg mb-2">{f.title}</h3>
            <p className="text-gray-400 text-sm leading-relaxed">{f.description}</p>
          </div>
        ))}
      </div>
    </section>
  );
}

// ── Footer ─────────────────────────────────────────────────────────────────
function Footer() {
  return (
    <footer className="border-t border-white/5 py-10 px-8 flex flex-col md:flex-row items-center justify-between gap-4 text-sm text-gray-600">
      <span>
        <span className="text-white font-medium">Glide</span> — made for macOS
      </span>
      <div className="flex items-center gap-6">
        <Link href="/privacy" className="hover:text-gray-400 transition-colors">Privacy</Link>
        <a href="mailto:support@getglide.app" className="hover:text-gray-400 transition-colors">Support</a>
      </div>
      <span>© {new Date().getFullYear()} Manasv Pareek</span>
    </footer>
  );
}

// ── Page ───────────────────────────────────────────────────────────────────
export default function Home() {
  return (
    <main className="min-h-screen bg-glide-bg text-white">
      <Nav />
      <Hero />
      <PanelMockup />
      <Features />
      <Footer />
    </main>
  );
}
