import { useEffect, useState } from "react";
import type { FormEvent } from "react";
import {
  ArrowDown, ArrowRight, ArrowUpRight, BookOpen, Check, CodeXml,
  LockKeyhole, Menu, Moon, Search, Shield, Sun, SunMoon, X,
} from "lucide-react";

type Channel = {
  available: boolean;
  version: string | null;
  firefoxESR: string | null;
  publishedAt: string | null;
  packages: Record<string, unknown>;
};
type ReleaseManifest = {
  architecture: string;
  channels: { development: Channel; stable: Channel };
};

function useManifest() {
  const [manifest, setManifest] = useState<ReleaseManifest | null>(null);
  useEffect(() => {
    fetch("/releases.json", { cache: "no-store" })
      .then((response) => (response.ok ? response.json() : Promise.reject()))
      .then(setManifest)
      .catch(() => setManifest(null));
  }, []);
  return manifest;
}

function Brand({ compact = false }: { compact?: boolean }) {
  return (
    <a className={`brand${compact ? " brand-compact" : ""}`} href="/" aria-label="Rose Browser home">
      <img src="/rose-mark.svg" alt="" />
      <span>rose<span className="brand-light">browser</span></span>
    </a>
  );
}

function Header() {
  const [open, setOpen] = useState(false);
  const [light, setLight] = useState(false);
  useEffect(() => {
    const saved = localStorage.getItem("rose-site-theme");
    const systemLight = window.matchMedia("(prefers-color-scheme: light)").matches;
    setLight(saved ? saved === "light" : systemLight);
    document.documentElement.dataset.theme = saved ?? (systemLight ? "light" : "dark");
  }, []);
  function toggleTheme() {
    const next = !light;
    setLight(next);
    document.documentElement.dataset.theme = next ? "light" : "dark";
    localStorage.setItem("rose-site-theme", next ? "light" : "dark");
  }
  const nav = <>
    <a href="/features">Features</a><a href="/privacy">Privacy</a><a href="/security">Security</a>
    <a href="/docs">Documentation</a>
  </>;
  return <header className="site-header"><div className="wrap header-inner">
    <Brand />
    <nav className={open ? "nav nav-open" : "nav"} aria-label="Main navigation">{nav}</nav>
    <div className="header-actions">
      <button className="icon-button theme-toggle" onClick={toggleTheme} aria-label={`Switch to ${light ? "dark" : "light"} theme`}>{light ? <Moon /> : <Sun />}</button>
      <a className="button button-small button-outline github-link" href="https://github.com/wmatewski/rose-browser"><CodeXml size={16}/> <span>GitHub</span><ArrowUpRight size={14}/></a>
      <button className="icon-button menu-toggle" onClick={() => setOpen(!open)} aria-label={open ? "Close menu" : "Open menu"}>{open ? <X/> : <Menu/>}</button>
    </div>
  </div></header>;
}

function BrowserConcept() {
  return <div className="browser-concept" aria-label="Rose Browser interface preview in progress">
    <div className="browser-topline"><div className="window-controls"><i/><i/><i/></div><span className="preview-label">Interface preview · in progress</span><span className="window-dot"/></div>
    <div className="browser-tabbar"><div className="tab-selected"><img src="/rose-mark.svg" alt=""/><span>New tab</span><X size={13}/></div><span className="tab-plus">+</span></div>
    <div className="browser-toolbar"><div className="toolbar-arrows">‹ <span>›</span> <span>↻</span></div><div className="address-field"><LockKeyhole size={13}/><span>Search or enter address</span></div><span className="toolbar-menu">•••</span></div>
    <div className="browser-page"><img src="/rose-mark.svg" alt=""/><span>Real interface screenshots will be added after a verified browser build.</span></div>
    <div className="browser-caption"><span>GECKO ENGINE</span><span>LINUX FIRST</span><span>REAL BUILD PENDING</span></div>
  </div>;
}

function DownloadPanel({ compact = false }: { compact?: boolean }) {
  const manifest = useManifest();
  const [channel, setChannel] = useState<"development" | "stable">("development");
  const [copied, setCopied] = useState(false);
  const available = manifest?.channels[channel]?.available ?? false;
  const command = `curl -fsSL https://browser.wojticore.eu/install.sh | bash -s -- --user-install --channel ${channel}`;
  async function copyCommand() {
    await navigator.clipboard.writeText(command);
    setCopied(true);
    window.setTimeout(() => setCopied(false), 1800);
  }
  return <div className={`download-panel${compact ? " download-panel-compact" : ""}`}>
    <div className="field-label"><span>Linux x86_64</span><span>Installs for this user</span></div>
    <div className="field-label channel-label"><span>Release channel</span><a href="/releases">About channels <ArrowUpRight size={13}/></a></div>
    <div className="channel-options">
      {(["development", "stable"] as const).map((value) => <button key={value} className={channel === value ? "channel-option selected" : "channel-option"} onClick={() => setChannel(value)} aria-pressed={channel === value}><span className="radio"/><span>{value === "development" ? "Development" : "Stable"}</span><small>{manifest?.channels[value]?.version ?? "Not released"}</small></button>)}
    </div>
    {available ? <div className="command-row"><code>{command}</code><button className="icon-button copy-button" onClick={copyCommand} aria-label="Copy installation command">{copied ? <Check/> : <BookOpen/>}</button></div> : <div className="availability-note"><span className="status-indicator"/>No verified {channel} build is published yet.</div>}
    {available && <button className="button button-primary command-copy" onClick={copyCommand}>{copied ? <Check/> : <BookOpen/>}{copied ? "Copied" : "Copy install command"}</button>}
    <p className="small-note">The installer verifies the signed release checksums and keeps the browser in your user account.</p>
  </div>;
}

function Home() {
  return <>
    <section className="hero wrap" data-enter>
      <div className="hero-copy"><p className="eyebrow"><span/>A Gecko browser for Linux</p><h1>Your browser.<br/><em>Not their</em> business.</h1><p className="hero-lede">A minimal, privacy-first browser built on Gecko. No AI. No unnecessary features. Just the web, on your terms.</p><div className="hero-actions"><a className="button button-primary" href="/download">Explore the download <ArrowDown size={16}/></a><a className="button button-outline" href="https://github.com/wmatewski/rose-browser"><CodeXml size={16}/> View the source <ArrowUpRight size={14}/></a></div><div className="hero-status"><span className="status-indicator"/>Development in progress <span className="status-separator">/</span> Linux x86_64</div></div>
      <BrowserConcept />
    </section>
    <section className="manifesto section-line"><div className="wrap manifesto-grid"><div className="section-index">01 <span>·</span> PRINCIPLES</div><h2>A browser should<br/>stay out of the way.</h2><p>Rose is being built around a quieter idea of browsing: fewer distractions, clear choices, and privacy controls that stay in your hands.</p></div></section>
    <section className="privacy-section wrap" id="privacy"><div className="section-index">02 <span>·</span> PRIVACY BY DESIGN</div><div className="three-columns"><article><Shield/><h3>Protection with intent</h3><p>Tracking protection, isolated site data and HTTPS-Only are part of the design. Security protections stay enabled.</p></article><article><LockKeyhole/><h3>Your choices stay yours</h3><p>Profiles for different protection needs, clear site permissions, and controls for network privacy are in the build scope.</p></article><article><BookOpen/><h3>Open and inspectable</h3><p>Rose is based on public Firefox ESR source. Its own changes are being kept reviewable and tied to a pinned upstream revision.</p></article></div></section>
    <section className="security-section section-line"><div className="wrap split-section"><div><div className="section-index">03 <span>·</span> SECURITY WITHOUT COMPROMISE</div><h2>Privacy should never<br/>come at security’s cost.</h2><p className="section-copy">Gecko’s process isolation, sandboxing, certificate validation and signed extension checks are core requirements. Resource savings will not come from weakening them.</p><a className="text-link" href="/security">Read the security approach <ArrowRight size={16}/></a></div><div className="process-diagram" aria-label="Illustration of browser process isolation"><div className="process-parent"><img src="/rose-mark.svg" alt=""/><span>Rose Browser process</span></div><div className="process-branches"><i/><i/><i/></div><div className="process-children"><span>Isolated<br/>content</span><span>Isolated<br/>content</span><span>Isolated<br/>content</span></div><p>Gecko sandboxing and Fission remain enabled.</p></div></div></section>
    <section className="focus-section wrap"><div className="section-index">04 <span>·</span> FOCUSED BY DEFAULT</div><div className="focus-row"><h2>No AI.<br/>No sponsored content.</h2><p>The product scope excludes generative AI, ads, sponsored suggestions and unnecessary marketing integrations. Each default will be verified against the built browser before release.</p></div><div className="focus-meta"><span>BASE</span><strong>Firefox ESR</strong><span>RENDERING</span><strong>Gecko</strong><span>FIRST PLATFORM</span><strong>Linux x86_64</strong></div></section>
    <section className="section-line"><div className="wrap feature-row"><div><div className="section-index">05 <span>·</span> BUILT-IN BLOCKING</div><h2>uBlock Origin,<br/>ready from the start.</h2></div><div><p className="section-copy">The plan is to ship the full signed uBlock Origin extension, with its normal controls and filter updates. Integration is not reported as complete until a real browser build verifies it.</p><a className="text-link" href="/features">See what is in development <ArrowRight size={16}/></a></div><div className="ublock-mark"><span>u</span><span>BLOCK<br/><small>ORIGIN</small></span></div></div></section>
    <section className="appearance-section wrap"><div className="section-index">06 <span>·</span> MADE TO FEEL YOURS</div><div className="appearance-row"><h2>Quiet in every<br/>detail.</h2><p>Rose is being designed for a clean, compact interface with light and dark themes, adaptable tabs and thoughtful controls for the parts you use every day.</p><div className="theme-swatches"><div className="swatch light-swatch"><i/><i/><i/><span>Light</span></div><div className="swatch dark-swatch"><i/><i/><i/><span>Dark</span></div></div></div><a className="text-link" href="/features">Explore interface goals <ArrowRight size={16}/></a></section>
    <section className="download-section section-line" id="download"><div className="wrap download-layout"><div><div className="section-index">07 <span>·</span> LINUX FIRST</div><h2>Choose your<br/>way in.</h2><p className="section-copy">A signed Development build will install into your Linux user account. Native packages for CachyOS, Arch Linux, Debian, Ubuntu and Fedora will follow after validation.</p><p className="integrity-note"><LockKeyhole size={14}/> Checksums, signatures and build provenance are release requirements.</p></div><DownloadPanel/></div></section>
    <section className="closing-section wrap"><div><div className="section-index">OPEN SOURCE · EARLY DEVELOPMENT</div><h2>Less browser.<br/><em>More freedom.</em></h2></div><div className="closing-links"><a className="button button-primary" href="https://github.com/wmatewski/rose-browser"><CodeXml size={16}/> Follow the source</a><a className="text-link" href="/roadmap">View the roadmap <ArrowRight size={16}/></a></div></section>
  </>;
}

const pages: Record<string, { title: string; lead: string; parts: [string, string][] }> = {
  "/features": { title: "A smaller surface. A considered browser.", lead: "Rose Browser is early in development. These are the product requirements, not a claim that every feature has shipped.", parts: [["A native Gecko browser", "The browser is based on Firefox ESR, Gecko and SpiderMonkey. Its interface is being customized in Firefox’s native browser UI."],["Tabs that adapt", "Horizontal and vertical tabs, groups, pinned tabs, compact density and an optional sidebar are in the implementation scope."],["A focused start", "A local new-tab experience is planned without news, ads, sponsored content or remote widgets."],["uBlock Origin", "The target is the full signed extension. A release must verify installation, updates and the extension panel in the built browser."]] },
  "/privacy": { title: "Privacy with visible controls.", lead: "Privacy settings must be testable, reversible and clear about their compatibility tradeoffs.", parts: [["Three protection profiles", "Standard prioritizes compatibility; Strict adds stronger Gecko fingerprinting protections and tighter WebRTC/speculative connection controls; Maximum adds session cleanup and optional JavaScript blocking."],["Network choices", "The design includes configurable DNS over HTTPS, HTTP/HTTPS/SOCKS5 proxy settings and exceptions for individual sites."],["Telemetry and suggestions", "Telemetry, studies, marketing and network search suggestions are disabled by default; security services remain enabled."],["Honest limits", "Rose Browser does not provide anonymity and is not a replacement for Tor Browser. A network-request inventory will accompany a verified release."]] },
  "/security": { title: "Security without shortcuts.", lead: "A privacy browser is only useful if it keeps the browser’s security boundaries intact.", parts: [["Gecko isolation", "Site isolation, Fission and process sandboxing must remain enabled in every profile."],["Trusted updates", "Upstream ESR revisions are pinned and signature-checked. Rose changes are reviewed as a patch series; updates are not merged automatically."],["Signed extensions", "Extension signature verification remains enabled. uBlock Origin must come from a trusted signed release."],["Release evidence", "SHA-256 checksums, package signatures, key fingerprints, SBOM and provenance are required before publication."]] },
  "/features/privacy": { title: "Privacy", lead: "Privacy controls and compatibility profiles for Rose Browser.", parts: [["Profiles", "Standard, Strict and Maximum will be implemented using existing Gecko protections."],["Site controls", "Manage permissions and exceptions without changing unrelated browser settings."]] },
  "/releases": { title: "No release is available yet.", lead: "Stable and Development downloads will appear here only after their packages and repository metadata have passed verification.", parts: [["Development", "The first target is 0.1.0-dev.1, with monotonic package versions across APT, DNF and Pacman."],["Stable", "Stable releases require an authorized owner or administrator and a reviewed version tag."],["Release evidence", "Each release will include checksums, signatures, SBOM and artifact provenance."]] },
  "/docs": { title: "Project documentation", lead: "The documentation tracks the current implementation and its known limits.", parts: [["Installation", "No verified package or repository is published yet."],["Building", "See the pinned ESR source and local build prerequisites.",],["Contributing", "Changes use pull requests, owner review and passing checks."],["Verification", "Release validation includes real installs and launch tests across supported distributions and display sessions."]] },
  "/docs/installation": { title: "Installation", lead: "A signed Development archive will install into your user account. Native packages are not published yet.", parts: [["User installation", "The installer verifies the signed checksums and installs the browser under your home directory without root access."],["Native packages", "CachyOS, Arch Linux, Debian, Ubuntu and Fedora are the priority targets for future system packages."]] },
  "/docs/installation/arch": { title: "CachyOS and Arch Linux", lead: "Pacman packages and signed repositories are planned. No repository is available yet.", parts: [["CachyOS", "CachyOS is a priority system. Installation and launch must be tested on a real CachyOS desktop."],["Arch Linux", "The installer will avoid partial upgrades and will ask before running a full system update when required."]] },
  "/docs/installation/debian": { title: "Debian and Ubuntu", lead: "APT packages and signed repositories are planned. No repository is available yet.", parts: [["Package verification", "APT repository metadata and packages will use signature verification."],["Installation", "The installer will use native apt and preserve user profiles during upgrades."]] },
  "/docs/installation/fedora": { title: "Fedora", lead: "RPM packages and DNF repositories are planned. No repository is available yet.", parts: [["Package verification", "DNF will verify repository metadata and RPM signatures."],["Desktop integration", "GNOME, KDE Plasma, Wayland and X11 launch behavior will be tested explicitly."]] },
  "/docs/building": { title: "Building from source", lead: "Rose Browser is based on the pinned Mozilla Firefox ESR source and Mozilla Mach.", parts: [["Upstream pin", "The repository records the ESR source tag, commit, signed checksum manifest and archive digest."],["Build resources", "Firefox builds need ample memory, storage and time. The current development host may be memory-constrained."],["Release gate", "A build is not a release until the resulting browser has launched and passed validation."]] },
  "/docs/contributing": { title: "Contributing", lead: "Rose Browser changes are reviewed and tested before they reach main.", parts: [["Pull requests", "Changes require another person's approval, CODEOWNERS review, passing checks and resolved discussions."],["Security", "Use private vulnerability reporting for security issues. Never weaken browser security to make checks pass."]] },
  "/docs/verification": { title: "Verify downloads", lead: "A published artifact must have evidence you can verify before installation.", parts: [["Checksums and signatures", "Verify SHA-256 and the package signature against the independently published key fingerprint."],["Build provenance", "Release metadata will link the source revision, workflow identity, SBOM and artifact provenance."]] },
  "/roadmap": { title: "The work ahead", lead: "A real Development release is the goal. These milestones are gated on evidence, not labels.", parts: [["01 · Browser base", "Build and run pinned Firefox ESR with Rose identity and reviewed native interface changes."],["02 · Privacy and performance", "Implement profiles and resource controls, then test privacy defaults and benchmark against the same ESR."],["03 · Linux packages", "Build, sign and test Debian, RPM and Pacman packages on priority distributions."],["04 · Public release", "Publish only after browser launches, repository updates and installer behavior are verified end-to-end."]] },
};

function ContentPage({ path }: { path: string }) {
  const page = pages[path] ?? pages["/docs"];
  useEffect(() => { document.title = `${page.title} — Rose Browser`; }, [page.title]);
  return <section className="content-page wrap"><div className="section-index">ROSE BROWSER <span>·</span> DOCUMENTATION</div><h1>{page.title}</h1><p className="content-lede">{page.lead}</p><div className="content-parts">{page.parts.map(([title, text]) => <article key={title}><span className="part-line"/><h2>{title}</h2><p>{text}</p></article>)}</div><a className="text-link" href="/">Back to home <ArrowRight size={16}/></a></section>;
}

function DownloadPage() {
  return <section className="content-page wrap download-page"><div className="section-index">ROSE BROWSER <span>·</span> DOWNLOAD</div><h1>Install when<br/>it’s ready.</h1><p className="content-lede">The signed Development build installs into your user account. Stable system packages will follow after validation.</p><DownloadPanel/><p className="integrity-note"><LockKeyhole size={14}/> The installer verifies the release signature and checksum before installing.</p></section>;
}

function Footer() {
  return <footer className="site-footer"><div className="wrap footer-top"><Brand compact/><span className="footer-slogan">Less browser. More freedom.</span><span className="footer-status"><i/> Development in progress</span></div><div className="wrap footer-bottom"><span>© Rose Browser Project · Open source</span><div><a href="/privacy">Privacy</a><a href="/security">Security</a><a href="/docs/contributing">Contributing</a><a href="https://github.com/wmatewski/rose-browser">Source <ArrowUpRight size={13}/></a></div></div></footer>;
}

type SearchProvider = "duckduckgo" | "brave" | "google";
const searchProviders: { id: SearchProvider; name: string; detail: string; endpoint: string }[] = [
  { id: "duckduckgo", name: "DuckDuckGo", detail: "Prywatność na pierwszym miejscu", endpoint: "https://duckduckgo.com/?q=" },
  { id: "brave", name: "Brave Search", detail: "Niezależna wyszukiwarka", endpoint: "https://search.brave.com/search?q=" },
  { id: "google", name: "Google", detail: "Znajdź to, czego szukasz", endpoint: "https://www.google.com/search?q=" },
];

function StartPage() {
  const [provider, setProvider] = useState<SearchProvider>("duckduckgo");
  const [theme, setTheme] = useState<"system" | "light" | "dark">("system");
  useEffect(() => {
    document.title = "Nowa karta — Rose Browser";
    document.documentElement.lang = "pl";
    try {
      const saved = localStorage.getItem("rose-search-provider") as SearchProvider | null;
      if (searchProviders.some((item) => item.id === saved)) setProvider(saved!);
      const savedTheme = localStorage.getItem("rose-start-theme");
      if (savedTheme === "light" || savedTheme === "dark") setTheme(savedTheme);
    } catch { /* Storage can be disabled; DuckDuckGo remains the default. */ }
  }, []);
  useEffect(() => {
    if (theme === "system") delete document.documentElement.dataset.startTheme;
    else document.documentElement.dataset.startTheme = theme;
  }, [theme]);
  function chooseProvider(next: SearchProvider) {
    setProvider(next);
    try { localStorage.setItem("rose-search-provider", next); } catch { /* Keep selection for this tab. */ }
  }
  function cycleTheme() {
    const next = theme === "system" ? "light" : theme === "light" ? "dark" : "system";
    setTheme(next);
    try {
      if (next === "system") localStorage.removeItem("rose-start-theme");
      else localStorage.setItem("rose-start-theme", next);
    } catch { /* Keep selection for this tab. */ }
  }
  function search(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const form = new FormData(event.currentTarget);
    const query = String(form.get("q") ?? "").trim();
    if (!query) return;
    const engine = searchProviders.find((item) => item.id === provider) ?? searchProviders[0];
    window.location.assign(`${engine.endpoint}${encodeURIComponent(query)}`);
  }
  return <main className="start-shell" data-enter>
    <header className="start-header">
      <a className="start-brand" href="/" aria-label="Rose Browser"><img src="/rose-mark.svg" alt=""/><span>Rose<span className="start-brand-light"> Browser</span></span></a>
      <div className="start-header-actions">
        <button className="start-theme-toggle" type="button" onClick={cycleTheme} aria-label={`Motyw: ${theme === "system" ? "systemowy" : theme === "light" ? "jasny" : "ciemny"}. Zmień motyw`} title={`Motyw ${theme === "system" ? "systemowy" : theme === "light" ? "jasny" : "ciemny"}`}>
          {theme === "system" ? <SunMoon size={16}/> : theme === "dark" ? <Moon size={16}/> : <Sun size={16}/>}
          <span>{theme === "system" ? "Systemowy" : theme === "light" ? "Jasny" : "Ciemny"}</span>
        </button>
        <a className="start-project-link" href="https://github.com/wmatewski/rose-browser">O projekcie <ArrowUpRight size={15}/></a>
      </div>
    </header>
    <section className="start-content" aria-labelledby="start-title">
      <div className="start-intro">
        <p className="start-kicker"><span/> TWÓJ SPOKOJNY PUNKT STARTU</p>
        <h1 id="start-title">Dokąd dziś<br/><em>zajrzymy?</em></h1>
        <p className="start-lede">Wyszukuj po swojemu. Ty wybierasz, gdzie zaczyna się Twoja droga po sieci.</p>
      </div>
      <form className="start-search" onSubmit={search} role="search">
        <label className="start-search-label" htmlFor="start-query">CZEGO SZUKASZ?</label>
        <div className="start-input-row"><Search size={21} aria-hidden="true"/><input id="start-query" name="q" type="search" placeholder="Wpisz temat, pytanie lub adres…" autoFocus autoComplete="off"/><button type="submit" aria-label="Szukaj"><span>Szukaj</span><ArrowRight size={18}/></button></div>
        <fieldset className="start-providers"><legend>Wyszukiwarka</legend>{searchProviders.map((item) => <button key={item.id} type="button" className={`start-provider${provider === item.id ? " selected" : ""}`} aria-pressed={provider === item.id} onClick={() => chooseProvider(item.id)}><span className="provider-radio"/><span className="provider-copy"><strong>{item.name}</strong><small>{item.detail}</small></span></button>)}</fieldset>
      </form>
      <nav className="start-links" aria-label="Szybkie linki"><span>SZYBKI DOSTĘP</span><a href="https://github.com/wmatewski/rose-browser">Kod źródłowy <ArrowUpRight size={13}/></a><a href="https://browser.wojticore.eu/releases">Wydania <ArrowUpRight size={13}/></a></nav>
    </section>
    <footer className="start-footer"><span><i/> Rose Browser · spokojniej po sieci</span><a href="/privacy">Ustawienia prywatności <ArrowUpRight size={13}/></a></footer>
  </main>;
}

export default function App() {
  const path = window.location.pathname.replace(/\/$/, "") || "/";
  if (path === "/start") return <StartPage/>;
  const routed = path === "/download" ? <DownloadPage/> : path === "/" ? <Home/> : <ContentPage path={path}/>;
  return <><a className="skip-link" href="#main">Skip to content</a><Header/><main id="main">{routed}</main><Footer/></>;
}
