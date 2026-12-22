import { expect, test } from "@playwright/test";

const chave = "devlearning-tema";

test.describe("alternância de tema", () => {
  test("visitante sem preferência, sistema claro: inicia em claro", async ({ page }) => {
    await page.emulateMedia({ colorScheme: "light" });
    await page.goto("/");
    await expect(page.locator("html")).toHaveAttribute("data-tema", "claro");
    await expect(page.getByRole("button", { name: /Automático/ })).toHaveAttribute("aria-pressed", "true");
  });

  test("sistema escuro com preferência automática: inicia em escuro", async ({ page }) => {
    await page.emulateMedia({ colorScheme: "dark" });
    await page.goto("/");
    await expect(page.locator("html")).toHaveAttribute("data-tema", "escuro");
    await expect(page.locator("html")).toHaveCSS("color-scheme", "dark");
  });

  test("escolha Escuro persiste após recarregar", async ({ page }) => {
    await page.emulateMedia({ colorScheme: "light" });
    await page.goto("/");
    await page.getByRole("button", { name: "Escuro" }).click();
    await expect(page.locator("html")).toHaveAttribute("data-tema", "escuro");
    await page.reload();
    await expect(page.locator("html")).toHaveAttribute("data-tema", "escuro");
    await expect(page.getByRole("button", { name: /Escuro/ })).toHaveAttribute("aria-pressed", "true");
    expect(await page.evaluate((k) => localStorage.getItem(k), chave)).toBe("escuro");
  });

  test("automático acompanha mudança do sistema sem recarregar", async ({ page }) => {
    await page.emulateMedia({ colorScheme: "light" });
    await page.goto("/");
    await page.getByRole("button", { name: "Automático" }).click();
    await expect(page.locator("html")).toHaveAttribute("data-tema", "claro");
    await page.emulateMedia({ colorScheme: "dark" });
    await expect(page.locator("html")).toHaveAttribute("data-tema", "escuro");
  });

  test("preferência gravada é aplicada antes da hidratação (sem flash)", async ({ page }) => {
    await page.emulateMedia({ colorScheme: "light" });
    await page.addInitScript((k) => localStorage.setItem(k, "escuro"), chave);
    await page.goto("/");
    // O atributo é definido pelo script inline. Não pode estar ausente nem claro.
    const valorInicial = await page.evaluate(() => document.documentElement.dataset.tema);
    expect(valorInicial).toBe("escuro");
  });

  test("seletor é operável pelo teclado", async ({ page }) => {
    await page.emulateMedia({ colorScheme: "light" });
    await page.goto("/");
    await page.getByRole("button", { name: "Claro" }).focus();
    await page.keyboard.press("Enter");
    await expect(page.getByRole("button", { name: "Claro" })).toHaveAttribute("aria-pressed", "true");
    await expect(page.locator("html")).toHaveAttribute("data-tema", "claro");
  });

  test("mudança de tema não perde o conteúdo da página", async ({ page }) => {
    await page.goto("/");
    await page.getByRole("button", { name: "Escuro" }).click();
    await expect(page.getByRole("heading", { level: 1 })).toHaveText("Plataforma de ensino de tecnologia");
    await expect(page.getByText("Supabase configurado em")).toBeVisible();
  });

  test("captura de evidência visual dos dois temas", async ({ page }, testInfo) => {
    await page.emulateMedia({ colorScheme: "light" });
    await page.goto("/");
    await page.getByRole("button", { name: "Claro" }).click();
    await expect(page.getByRole("button", { name: "Claro" })).toHaveAttribute("aria-pressed", "true");
    await page.waitForTimeout(400); // espera a transição de cor terminar
    await page.screenshot({ path: `docs/evidencias/tema-claro-${testInfo.project.name}.png`, fullPage: true });
    await page.getByRole("button", { name: "Escuro" }).click();
    await expect(page.getByRole("button", { name: "Escuro" })).toHaveAttribute("aria-pressed", "true");
    await page.waitForTimeout(400);
    await page.screenshot({ path: `docs/evidencias/tema-escuro-${testInfo.project.name}.png`, fullPage: true });
  });
});
