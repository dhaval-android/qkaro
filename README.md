# QKaro Salon — Multi-Platform Flutter App (Android, iOS & Web)

Walk-in salon token booking, real-time queue tracking, and a **Salon Owner Partner Portal** built with **Clean MVVM Architecture**, **Riverpod 3.x**, **GoRouter**, **Dio** (JSON-RPC 2.0), **SharedPreferences**, and the **Electric Queue** design system.

---

## Dual-Flow Architecture

### 1. Customer Flow (`Find a Salon`)
1. **Splash Screen** (`lib/ui/features/splash/views/splash_screen.dart`) — Restores any saved Partner or Customer session automatically; otherwise offers **Find a Salon** or **Salon Owner? Register Here**.
2. **Scan QR / Enter Salon Code** (`lib/ui/features/scan_qr/views/scan_qr_screen.dart`) — Live QR camera scanner (`mobile_scanner`), gallery QR upload, clipboard paste, or manual entry (`QK-00002`), calling `POST /api/qkaro/salon/about/us` and caching locally.
3. **Salon Detail (Home)** (`lib/ui/features/salon_detail/views/salon_detail_screen.dart`) — Banner image (Base64 or URL via `SalonImage`), hours, share link, Quick Actions (**Book Token**, **Live Status**, **Our Services**, **About Salon**), and **Reset & Scan Another Salon** settings sheet.
4. **Customer Input** (`lib/ui/features/customer_details/views/customer_details_screen.dart`) — Collects Name, 10-digit Mobile, Gender, Age, displays `advance_amount`, `tax_amount`, `Platform_fee`, `total_amount`, and submits `POST /api/qkaro/salon/book_token/with/payment`.
5. **Our Services** (`lib/ui/features/select_services/views/select_services_screen.dart`) — Fetches `POST /api/qkaro/salon/service` with FontAwesome `fa-*` icon mapping.
6. **About Salon** (`lib/ui/features/salon_detail/views/about_salon_screen.dart`) — Full address, emergency phone, experience, performance, weekly schedule, policy, and Reset Salon button.
7. **Token Confirmation Slip** (`lib/ui/features/token_confirmation/views/token_confirmation_screen.dart`) — Displays `queu_number`, verified payment banner, visitor details, and `"Track Live Token Queue"`.
8. **Live Token Status** (`lib/ui/features/live_token_status/views/live_token_status_screen.dart`) — Polls `POST /api/qkaro/salon/live_status` every 15s and highlights the patron's `queu_id`.

### 2. Salon Owner / Partner Portal Flow (`Salon Owner? Register Here`)
1. **Salon Owner Login** (`lib/ui/features/partner/views/partner_login_screen.dart`) — Username/mobile + password sign-in, `"Keep this device registered"` persistence, and links to registration or customer queue mode.
2. **Salon Profile Setup** (`lib/ui/features/partner/views/partner_register_screen.dart`) — Banner photo upload (Base64 encoded), Salon & Owner details, username, password strength checklist, physical address (`Use GPS`), and category chips.
3. **Verify OTP** (`lib/ui/features/partner/views/partner_verify_otp_screen.dart`) — 6-digit OTP boxes, countdown timer, SMS/WhatsApp resend, and mobile number edit.
4. **Partner Dashboard** (`lib/ui/features/partner/views/partner_dashboard_screen.dart`) — Live operational stats + quick links to Live Queue & Token Board, Store QR & Counter Code, Services Catalog, Salon Profile & Hours, and Sign Out.

---

## API Configuration (`lib/core/config/app_config.dart`)

- Customer APIs are live by default (`useMockData = false`, `apiBaseUrl = 'https://qkaro.in'`).
- Partner Portal defaults to `useMockPartnerData = true` until Partner JSON-RPC endpoints are supplied (`--dart-define=USE_MOCK_PARTNER_DATA=false`).
