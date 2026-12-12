# KINI007 Service-Role Key Exposure Audit — Preparation Branch

**Repository:** `titu007123/kini007`  
**Branch reviewed:** `release/production-preparation`  
**Review basis:** GitHub repository tree and selected browser-facing source files fetched from the branch.  
**Scope:** Static source inspection for service-role/secret-key indicators.  
**Status:** Partial source review; not a complete secret scan or live deployment verification.

## 1. Executive summary

No Supabase `service_role` key or service-role credential was identified in the selected browser-facing source files reviewed. The inspected browser clients initialize Supabase using `cfg.publishableKey` or an equivalent configured public key.

The shared `supabase-config.js` explicitly documents that only a publishable key belongs in browser configuration and that a secret/service_role key must never be placed there. Its current contents expose a Supabase URL and a key with the `sb_publishable_` prefix. That is a publishable key, not a service-role key.

**Conclusion:** No service-role key exposure was found in the inspected source files. This is not proof that no secret exists anywhere in the repository, Git history, downloadable archives, GitHub Actions, Supabase settings, or deployed GitHub Pages assets.

## 2. Files inspected

The following browser-facing files were fetched from `release/production-preparation` and searched for indicators including `service_role`, `SUPABASE_SERVICE_ROLE_KEY`, `serviceRole`, `service_role_key`, JWT-like key prefixes, and Supabase client initialization:

| File | Observation |
|---|---|
| `supabase-config.js` | Contains Supabase URL and `sb_publishable_` key; comment warns against service-role/secret keys in browser config |
| `app.js` | No service-role/secret-key indicator matched |
| `admin.js` | Creates client using `cfg.publishableKey` |
| `admin-advanced.js` | Creates client using `cfg.publishableKey` |
| `seller.js` | Uses configured key; no service-role indicator matched |
| `seller-dashboard.js` | Creates client using `cfg.publishableKey` |
| `membership.js` | Creates client using `cfg.publishableKey` |
| `membership-admin.js` | Creates client using `cfg.publishableKey` |
| `kini007-affiliate-analytics.js` | Creates client using `cfg.publishableKey` |
| `index.html` | No service-role/secret-key indicator matched |
| `admin.html` | No service-role/secret-key indicator matched |
| `seller.html` | No service-role/secret-key indicator matched |
| `membership.html` | No service-role/secret-key indicator matched |

## 3. Findings

### Finding A — Browser configuration uses a publishable key

The inspected `supabase-config.js` defines `window.KINIOO7_SUPABASE` with:
- Supabase project URL: `https://evyjhwbijoxquorfqqcy.supabase.co`
- Key prefix: `sb_publishable_`

A publishable key is intended for browser use. It is not equivalent to a secret/service-role key. Security must therefore be enforced through RLS, grants, and server-side controls rather than by treating the publishable key as secret.

### Finding B — Selected browser clients use the configured publishable key

The inspected admin, advanced admin, seller dashboard, membership, membership-admin, and affiliate analytics clients initialize with `cfg.publishableKey`. No literal service-role key was observed in those files.

### Finding C — Repository-wide absence is not established

This review did not inspect:
- every tracked text file or every historical Git commit;
- binary/downloadable ZIP archives in the repository;
- GitHub Actions secrets or environment variables;
- Supabase project secrets or Edge Function secrets;
- the currently deployed GitHub Pages asset contents and browser network requests;
- any external hosting, build artifact, or local deployment package.

GitHub secret-scanning configuration and alert status were not available through this review. Therefore the finding is limited to the listed source files and the branch snapshot.

## 4. Required follow-up checks

1. In GitHub, review repository Security → Secret scanning (if available) and resolve any Supabase secret/service-role alerts. Do not paste credentials into chat or commit them to the repository.
2. Search the full Git history and downloadable archives for accidental credential commits. If a secret/service-role key was ever exposed publicly, rotate it in Supabase even if the current file no longer contains it.
3. Confirm that GitHub Pages serves the intended `supabase-config.js` from the intended branch and that browser network/source inspection shows only the publishable key.
4. Check GitHub Actions variables/secrets and Supabase Edge Function secrets without disclosing their values.
5. Keep service-role credentials only in trusted server-side execution environments. Never place them in `supabase-config.js`, HTML, browser JavaScript, ZIP packages intended for users, or public GitHub files.

## 5. Change-control statement

This was a read-only static source review. No application code, keys, GitHub settings, Supabase settings, Production data, deployment, or main branch content was modified. No key rotation was performed. The result is not a certification that all repository history or deployed artifacts are secret-free.
