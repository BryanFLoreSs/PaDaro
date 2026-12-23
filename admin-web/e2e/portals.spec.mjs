import { test, expect } from '@playwright/test';

const STORAGE_KEY = 'sb-example-auth-token';

async function seedMockSession(page, userId = 'auth-user-1', email = 'staff@padaro.ph') {
  await page.addInitScript(
    ({ key, uid, mail }) => {
      const expiresAt = Math.floor(Date.now() / 1000) + 3600;
      window.localStorage.setItem(
        key,
        JSON.stringify({
          access_token: 'mock-access-token',
          token_type: 'bearer',
          expires_in: 3600,
          expires_at: expiresAt,
          refresh_token: 'mock-refresh-token',
          user: {
            id: uid,
            aud: 'authenticated',
            role: 'authenticated',
            email: mail,
          },
        }),
      );
    },
    { key: STORAGE_KEY, uid: userId, mail: email },
  );
}

async function mockSupabaseApis(page, { accountRow }) {
  await page.route('**/auth/v1/**', async (route) => {
    await route.fulfill({
      status: 200,
      contentType: 'application/json',
      body: JSON.stringify({
        id: 'auth-user-1',
        aud: 'authenticated',
        role: 'authenticated',
        email: 'staff@padaro.ph',
      }),
    });
  });

  await page.route('**/storage/v1/**', async (route) => {
    await route.fulfill({
      status: 200,
      contentType: 'application/json',
      body: JSON.stringify([]),
    });
  });

  await page.route('**/rest/v1/**', async (route) => {
    const req = route.request();
    const url = req.url();
    const accept = req.headers()['accept'] || '';

    if (url.includes('/rest/v1/user_accounts')) {
      const wantsObject = accept.includes('application/vnd.pgrst.object+json');
      if (!accountRow) {
        await route.fulfill({
          status: wantsObject ? 406 : 200,
          contentType: 'application/json',
          body: JSON.stringify(
            wantsObject
              ? {
                  code: 'PGRST116',
                  details: 'The result contains 0 rows',
                  hint: null,
                  message: 'JSON object requested, multiple (or no) rows returned',
                }
              : [],
          ),
        });
        return;
      }
      await route.fulfill({
        status: 200,
        contentType: 'application/json',
        body: JSON.stringify(wantsObject ? accountRow : [accountRow]),
      });
      return;
    }

    if (url.includes('/rest/v1/rpc/get_my_notifications')) {
      await route.fulfill({ status: 200, contentType: 'application/json', body: JSON.stringify([]) });
      return;
    }

    if (url.includes('/rest/v1/rpc/log_app_telemetry')) {
      await route.fulfill({ status: 200, contentType: 'application/json', body: JSON.stringify(null) });
      return;
    }

    if (url.includes('/rest/v1/equipment_categories')) {
      await route.fulfill({
        status: 200,
        contentType: 'application/json',
        body: JSON.stringify([{ category_id: 1, category_name: 'Power Tools' }]),
      });
      return;
    }

    await route.fulfill({
      status: 200,
      contentType: 'application/json',
      body: JSON.stringify([]),
    });
  });
}

test.describe('Admin & Moderator Portal RBAC', () => {
  test('System Administrator accesses Admin Portal and navigates across sections', async ({ page }) => {
    const pageErrors = [];
    page.on('pageerror', (err) => pageErrors.push(err.message));

    await seedMockSession(page);
    await mockSupabaseApis(page, {
      accountRow: {
        user_id: 1,
        full_name: 'System Admin',
        account_role: 'administrator',
        account_status: 'active',
      },
    });

    await page.goto('/admin/overview');

    await expect(page.getByRole('button', { name: 'Business Overview' })).toBeVisible();
    await expect(page.getByRole('button', { name: 'System Health' })).toBeVisible();
    await expect(page.getByRole('button', { name: 'Accounts & Team' })).toBeVisible();
    await expect(page.getByRole('button', { name: 'Listings' })).toBeVisible();
    await expect(page.getByRole('button', { name: 'Farm Jobs' })).toBeVisible();
    await expect(page.getByRole('button', { name: 'Transactions' })).toBeVisible();

    await page.getByRole('button', { name: 'Accounts & Team' }).click();
    await expect(page).toHaveURL(/\/admin\/accounts$/);

    await page.getByRole('button', { name: 'Farm Jobs' }).click();
    await expect(page).toHaveURL(/\/admin\/jobs$/);

    expect(pageErrors).toEqual([]);
  });

  test('Web Moderator (web_admin) is redirected from /admin to /moderator', async ({ page }) => {
    const pageErrors = [];
    page.on('pageerror', (err) => pageErrors.push(err.message));

    await seedMockSession(page);
    await mockSupabaseApis(page, {
      accountRow: {
        user_id: 2,
        full_name: 'Portal Mod',
        account_role: 'web_admin',
        account_status: 'active',
      },
    });

    await page.goto('/admin/overview');

    await expect(page).toHaveURL(/\/moderator\/(listings|ids|watchlist|jobs)/);
    await expect(page.getByText('Portal Mod')).toBeVisible();
    expect(pageErrors).toEqual([]);
  });

  test('Unauthorized resident sees Administrator access required screen', async ({ page }) => {
    await seedMockSession(page);
    await mockSupabaseApis(page, { accountRow: null });

    await page.goto('/admin/overview');

    await expect(page.getByRole('heading', { name: /administrator access required/i })).toBeVisible();
    await expect(page.getByRole('button', { name: /sign out/i })).toBeVisible();
  });
});
