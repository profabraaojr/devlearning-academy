import { defineConfig, devices } from "@playwright/test";

// Usa o Chrome instalado no sistema (PLAYWRIGHT_CHROME ou /usr/bin/google-chrome),
// para não depender do download de navegadores pelo Playwright.
const chrome = process.env.PLAYWRIGHT_CHROME ?? "/usr/bin/google-chrome";

export default defineConfig({
  testDir: "./e2e",
  timeout: 30_000,
  use: {
    baseURL: "http://localhost:3100",
    launchOptions: { executablePath: chrome },
  },
  projects: [
    { name: "desktop", use: { ...devices["Desktop Chrome"], viewport: { width: 1280, height: 800 } } },
    { name: "celular", use: { ...devices["Desktop Chrome"], viewport: { width: 390, height: 844 } } },
  ],
  webServer: {
    command: "npx next start -p 3100",
    url: "http://localhost:3100",
    reuseExistingServer: true,
    timeout: 60_000,
  },
});
