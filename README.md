# NearHelp MVP

A mobile-first, responsive service-discovery web app prototype built with plain HTML, CSS and JavaScript. There was no existing project in the workspace, so this deliberately uses a zero-build setup that is easy to inspect and extend.

## Run locally

1. Extract `nearhelp.zip`.
2. Open a terminal in the `nearhelp` folder.
3. Run `python -m http.server 8000` (or any static web server).
4. Visit `http://localhost:8000`.

You can also open `index.html` directly, although a local server is recommended for browser geolocation permissions.

## Included in this MVP

- Landing page with separate seeker and provider journeys.
- Service categories and category extensibility in `app.js`.
- Search by service, provider, description and area; category, distance, availability and rating filters.
- List and map-preview modes; map/directions links use OpenStreetMap / Google Maps URL schemes.
- Browser geolocation permission flow and manual location entry. Exact distance sorting requires GPS or manually entered coordinates. A city-only manual entry supports text search but does not invent distances.
- Provider profile creation/editing, international E.164 phone validation, optional WhatsApp, availability, price, coordinates and public-contact consent.
- Service request form with urgency and emergency disclaimer; hotel listings do not show a repair booking action.
- English/Sinhala selector for core navigation copy.
- Local browser persistence using `localStorage`; all seeded providers are marked DEMO DATA and Not verified.
- Empty states, validation feedback, privacy notes and responsive layouts.

## Demo limitations (not production services)

- Authentication is not implemented. The account notice explains that the current session is local demo mode.
- Profiles and requests are stored only in this browser's `localStorage`; they are not shared between users or devices.
- Incoming requests are locally simulated and are not delivered to providers.
- Seed providers and their ratings, availability, phone numbers, prices and locations are fictional demo data. Do not call or rely on them.
- The map panel is a location/pin preview and an external OpenStreetMap link, not a live interactive map tile experience.
- Manual city/address text is not geocoded. For accurate distance calculations, allow browser location or enter latitude and longitude.
- No identity, business or provider verification has been performed; profiles are marked Not verified.

## Production integrations to add

1. **Authentication:** Supabase Auth, Firebase Authentication, or an equivalent OIDC provider. Add phone/email verification, rate limits, secure sessions and account recovery.
2. **Database/API:** Supabase Postgres + PostGIS, Firebase, or a secured backend. Store provider profiles, service categories, requests, consent and audit events. Enforce row-level access rules; never trust client-side role checks.
3. **Maps/geocoding:** Mapbox, Google Maps Platform, or OpenStreetMap-based geocoding/routing provider. Keep API keys restricted and proxy secret operations server-side. Use server-side geospatial queries for nearest-provider ranking.
4. **Messaging:** WhatsApp deep links only for provider-consented WhatsApp numbers; for in-app notifications use Firebase Cloud Messaging or a trusted SMS/WhatsApp Business provider with consent and applicable regional compliance.
5. **Verification/moderation:** Implement document/business checks, review workflows, abuse reporting and moderation before displaying any verified badge.
6. **Deployment/security:** HTTPS hosting, server-side validation, spam/rate limiting, CAPTCHA where appropriate, privacy policy, retention controls, data export/deletion and country-specific legal review.

## Suggested data model

- `users(id, role, auth_subject, created_at)`
- `providers(id, user_id, display_name, phone_e164, whatsapp_opt_in, public_contact_consent, description, country_code, service_area, address, location geography(Point,4326), availability, price_text, verification_status)`
- `provider_categories(provider_id, category_id)`
- `categories(id, name, active)`
- `service_requests(id, seeker_id, provider_id nullable, category_id, description, location geography(Point,4326), urgency, status, created_at)`

Never publish a seeker's precise coordinates by default. Share a request location only with the selected provider after clear consent.


## Real authentication + database milestone (Supabase)

The project now includes a Supabase Auth and PostgreSQL adapter. It stays in local demo mode until you configure a Supabase project.

### Enable real accounts and shared storage

1. Create a project at https://supabase.com/.
2. In **Project Settings → API**, copy the Project URL and the publishable/anon key.
3. Paste those two public client values into `supabase-config.js`. Do not use a `service_role` key in frontend code.
4. In **SQL Editor**, run the complete `supabase-schema.sql` script. It creates user profiles, provider profiles, service requests, indexes, and Row Level Security policies.
5. In **Authentication → Providers**, enable Email. Configure the site URL and allowed redirect URLs for your local and deployed app. Email confirmation is controlled by your Supabase Auth settings.
6. Serve the app over localhost/HTTPS. Open it and create a seeker or provider account.

### What becomes real after configuration

- Email/password sign-up and sign-in through Supabase Auth.
- User role metadata (`seeker` or `provider`) and a database profile row.
- Provider profiles saved to PostgreSQL and publicly readable only when the provider explicitly consents to public contact details.
- Service requests stored with the signed-in seeker ID. Row Level Security limits request visibility to the seeker and the selected provider.
- Existing sample providers remain visibly marked `DEMO DATA`; they are not written to the database.

### Still demo / not yet production complete

- If `supabase-config.js` is blank, the app stays in local demo mode.
- The current email/password implementation does not include social login, MFA, phone OTP, password reset UI, or email template customization.
- Provider inbox can read requests assigned to that provider. Request status updates are intentionally disabled until a server-side workflow is added. Requests sent to fictional demo listings are not delivered to a real provider.
- Provider verification is not performed. New profiles remain `not_verified`.
- No live geocoding, map tiles, push notifications, or WhatsApp Business API is connected. WhatsApp links are only displayed when a provider opts in.

### Security notes

- Frontend code uses only the Supabase publishable/anon key. Never expose the service-role key.
- Run the SQL schema before using the connected app; RLS must remain enabled.
- Public provider rows are visible only when `public_contact_consent = true`. Do not store a seeker's exact GPS coordinates in the public provider profile.
- Use HTTPS in production, restrict Auth redirect URLs, enable email verification, configure rate limits/CAPTCHA, and publish a privacy policy before launch.
