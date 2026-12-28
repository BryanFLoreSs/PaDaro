# PaDaro legal documents

PaDaro's Privacy Policy and Terms and Conditions come from one source file:
[`mobile/lib/legal/legal_content.dart`](../../mobile/lib/legal/legal_content.dart).

| Copy | Where | How it is made |
| --- | --- | --- |
| In-app | Profile → Privacy Policy / Terms and Conditions, and links on the sign-up screen | Read directly from the source file (works offline) |
| Public web pages | [`landing/privacy.html`](../../landing/privacy.html), [`landing/terms.html`](../../landing/terms.html), [`landing/delete-account.html`](../../landing/delete-account.html) | Generated |
| Review copies | [`privacy.md`](privacy.md), [`terms.md`](terms.md), [`delete-account.md`](delete-account.md) | Generated |

## Editing

1. Edit `mobile/lib/legal/legal_content.dart`.
2. If the meaning changes, update `legalVersion` and `legalEffectiveDate`.
3. From `mobile/`, run:

   ```bash
   dart run tool/generate_legal_pages.dart
   ```

4. Commit the source file and the regenerated pages together.

## Agreement record

Sign-up cannot continue until the resident ticks "I agree". The app saves
`legal_version` and `legal_accepted_at` in the Supabase Auth user metadata
(`auth.users.raw_user_meta_data`). No database migration was needed. Residents
can edit their own metadata through the Auth API, so this is a convenience
record, not tamper-proof evidence. If the group needs a stronger record, add a
migration for an append-only acceptance table written by a database function.

## Information Requiring Group Confirmation

These drafts are not legal advice. Have a qualified legal adviser review them before real users rely on PaDaro.

- [ ] **Contact email.** Replace `legalContactEmail` (now a placeholder).
- [ ] **Data Protection Officer.** Replace `legalDataProtectionOfficer` with
      the confirmed person or office.
- [ ] **Who operates PaDaro.** Replace `legalOperatorName` and
      `legalOperatorAddress` with the registered operator (the personal
      information controller) and its address.
- [ ] **Dispute review.** The Terms now say PaDaro reviews disputes the
      owner and renter cannot settle. Decide who does that and how.
- [ ] **Heavy equipment and vehicles.** Decide what the Terms require for
      machinery and vehicles: operator or driver licenses, LTO registration,
      fuel, insurance, and liability for injuries.
- [ ] **Retention periods.** The draft keeps booking, payment, and wallet
      records "as long as needed". Decide concrete periods, for example
      5 years for payment records.
- [x] **Self-service account deletion.** Residents request it from
      Profile → Delete my account; administrators approve or decline it under
      Accounts & Team. The public steps are in
      [`landing/delete-account.html`](../../landing/delete-account.html); use
      its hosted URL for the Google Play "Delete account URL" field. Apply
      migration `20261209000000_account_deletion_requests.sql` first.
- [x] **Photo files after deletion.** Deleting or deactivating an account
      queues its `resident-ids` and `profile-avatars` paths in
      `public.storage_cleanup_queue` via migration
      `20261226000000_account_deletion_storage_cleanup.sql`. Approving in
      `admin-web` triggers the `cleanup-deleted-account-storage` Edge Function
      to remove the files from Supabase Storage.
- [x] **On-app balance top-ups and cash-out.** Residents can top up their
      on-app balance via PayMongo GCash (`create-wallet-topup-checkout`) and
      request GCash or Maya withdrawals (`wallet_withdrawals` /
      `WithdrawalRequestsPanel`). Confirm final payout SLA and fee disclosures
      with the group before release.
- [ ] **Prohibited items list.** Decide and publish it.
- [ ] **Account restrictions for late returns.** The Terms say late returns
      "may lead to restrictions". Decide what PaDaro will actually do.
