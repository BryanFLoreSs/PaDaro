import { test, expect } from '@playwright/test';

test.describe('Admin Web Auth Flow', () => {
  test.beforeEach(async ({ page }) => {
    // Keep E2E offline-safe by mocking any Supabase Auth requests.
    await page.route('**/auth/v1/**', async (route) => {
      await route.fulfill({
        status: 200,
        contentType: 'application/json',
        body: JSON.stringify({}),
      });
    });
  });

  test('renders login form cleanly without uncaught page errors', async ({ page }) => {
    const pageErrors = [];
    page.on('pageerror', (err) => pageErrors.push(err.message));

    await page.goto('/');

    await expect(page.getByRole('heading', { name: /padaro staff portal/i })).toBeVisible();
    await expect(page.locator('input[name="email"]')).toBeVisible();
    await expect(page.locator('input[name="password"]')).toBeVisible();
    await expect(page.getByRole('button', { name: /^sign in$/i })).toBeVisible();
    expect(pageErrors).toEqual([]);
  });

  test('validates empty submission and focuses email field', async ({ page }) => {
    await page.goto('/');
    await page.getByRole('button', { name: /^sign in$/i }).click();

    await expect(page.locator('#login-email-error, [id*="email-error"]')).toBeVisible();
    await expect(page.locator('input[name="email"]')).toBeFocused();
  });

  test('toggles password visibility and aria-pressed state', async ({ page }) => {
    await page.goto('/');
    const passwordInput = page.locator('input[name="password"]');
    const toggleBtn = page.getByRole('button', { name: /show password/i });

    await expect(passwordInput).toHaveAttribute('type', 'password');
    await expect(toggleBtn).toHaveAttribute('aria-pressed', 'false');

    await toggleBtn.click();
    await expect(passwordInput).toHaveAttribute('type', 'text');
    await expect(page.getByRole('button', { name: /hide password/i })).toHaveAttribute('aria-pressed', 'true');
  });

  test('navigates to Forgot password? and returns to Sign in', async ({ page }) => {
    await page.goto('/');
    await page.getByRole('button', { name: /forgot password\?/i }).click();

    await expect(page.getByRole('button', { name: /back to sign in/i })).toBeVisible();
    await expect(page.locator('input[name="email"]')).toBeVisible();
    await page.getByRole('button', { name: /back to sign in/i }).click();
    await expect(page.getByRole('button', { name: /^sign in$/i })).toBeVisible();
  });

  test('shows invalid credentials error when mocked Supabase returns 400 invalid_credentials', async ({ page }) => {
    await page.route('**/auth/v1/token**', async (route) => {
      await route.fulfill({
        status: 400,
        contentType: 'application/json',
        body: JSON.stringify({
          code: 'invalid_credentials',
          error_code: 'invalid_credentials',
          msg: 'Invalid login credentials',
        }),
      });
    });

    await page.goto('/');
    await page.locator('input[name="email"]').fill('admin@padaro.ph');
    await page.locator('input[name="password"]').fill('wrong-password');
    await page.getByRole('button', { name: /^sign in$/i }).click();

    await expect(page.getByText('The email or password is incorrect.')).toBeVisible();
  });
});
