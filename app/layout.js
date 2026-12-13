import "./globals.css";

export const metadata = {
  title: "Aguja Negra · DataDriven CRM",
  description: "Single source of truth for an (invented) tattoo studio in Madrid",
};

export default function RootLayout({ children }) {
  return (
    <html lang="en">
      <body>
        <header className="topbar">
          <a href="/" className="brand">Aguja Negra <span>· DataDriven CRM</span></a>
          <nav>
            <a href="/contacts">Contacts</a>
            <a href="/segments">Segments</a>
            <a href="/quality">Data quality</a>
            <a href="/identity">Identity rule</a>
          </nav>
        </header>
        <main className="page">{children}</main>
        <footer className="footer">
          All data on this site is invented. No real person appears here.
        </footer>
      </body>
    </html>
  );
}
