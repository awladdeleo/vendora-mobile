# Vendora — Flutter storefront (multi & single vendor)

Customer app for the Vendora Laravel backend (`C:\laragon\www\E-Commerce`).
The full UI/UX and shopping flows are implemented against an in-memory
`MockShopRepository`; swap it for an HTTP implementation when the backend
exposes a JSON API.

## Run

```bash
flutter pub get
flutter run -d chrome        # or an Android/iOS device
flutter test                 # logic tests + screen smoke tests
```

Demo login: `demo@vendora.com` / `123456` · password-reset code: `1234`
Coupons: `WELCOME10`, `SAVE5`, `FREESHIP`, `TECH15` (TechNest only), `GLOW20`, `SUMMER25` (expired)

## Features

- **Browse:** home (banners, categories, flash sale, top stores, trending, brands, blog), category tree, search with suggestions and history, product listing with filters, sort and grid/list views
- **Product:** gallery with zoom, variants (size/colour/storage) with price deltas, wholesale tiers, flash-sale countdown, delivery and warranty info, store card, specs, reviews, related products, compare, wishlist, share
- **Multi-vendor:** store directory, store pages (follow, chat, coupons), cart grouped by store, per-store shipping, chat with sellers. Toggle **Settings → Multi-vendor marketplace** to switch to single-vendor mode
- **Checkout:** address book, delivery methods, 6 payment methods (COD, card, bKash, Nagad, PayPal, Stripe) with a mock gateway, coupons, VAT, order notes
- **Orders:** status tabs matching `Order::ORDER_STATUS_*`, timeline, cancel, pay later, invoice, buy again, refund requests (`Refund::REFUND_STATUS_*`), product reviews, guest order tracking
- **Account:** login/register/social login/forgot password, profile, addresses, change password, notifications, support tickets, messages, followed stores, settings (theme, language, currency)
- Light and dark themes, responsive layout (bottom nav on phones, navigation rail on wide screens)

## Structure

```
lib/
  core/        config, theme, helpers (money formatting, validators, navigation)
  data/        models, ShopRepository (API contract), MockShopRepository, demo catalog
  state/       providers: settings, auth, catalog, cart, wishlist/compare, orders, account
  widgets/     shared UI (product cards, add-to-cart sheet, countdown, buttons…)
  screens/     one folder per feature
```

## Connecting the Laravel backend

1. Add JSON endpoints (e.g. `routes/api.php` with Sanctum) mirroring the web
   routes in `routes/frontend.php`, such as `shop`, `product/{slug}`, `stores`,
   `flash-sales`, `user/orders`, `user/refund-request/{key}`,
   `user/review/{key}`, `user/support`, `user/conversations`, and `track-order`.
2. Implement `ShopRepository` with `http`/`dio` calls to `AppConfig.apiBaseUrl`.
3. Replace `MockShopRepository()` in `lib/main.dart`.
4. Read `multiVendor` from the backend setting instead of the Settings toggle.

Demo product data and images come from dummyjson.com (`lib/data/seed_products.dart`).
