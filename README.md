# Coin Shelf

Projekt zaliczeniowy z przedmiotu **Programowanie w Internecie**.

Monorepo (Dart workspace):

| Katalog    | Opis                                                         |
|------------|--------------------------------------------------------------|
| `app/`     | Frontend – Flutter (web)                                     |
| `backend/` | Backend – serwer REST w Dart (`shelf`, `shelf_router`)       |
| `shared/`  | Wspólny kod (modele, DTO, walidacja) używany przez app i backend |

Infrastruktura: PostgreSQL + pgAdmin uruchamiane przez `docker-compose.yml` (konfiguracja w `.env`).

**Język:** interfejs aplikacji jest po angielsku, podobnie jak kod, komentarze i komunikaty skryptów. Dane katalogu z Numista API (tytuły, opisy monet) też są po angielsku. Po polsku jest tylko ta dokumentacja (README).

## Uruchomienie

Wymagania: Docker, [FVM](https://fvm.app/) (wersja Fluttera z `.fvmrc`).

1. Skopiuj `.env.example` do `.env` i uzupełnij wartości. Obowiązkowy jest `JWT_SECRET` (serwer bez niego nie wystartuje, np. `openssl rand -hex 32`). `NUMISTA_API_KEY` (darmowy klucz z https://en.numista.com/api/) jest potrzebny tylko do importu prosto z Numista API – przy wczytaniu katalogu z pliku (krok 3) można go pominąć.
2. Zainstaluj zależności i uruchom bazę:

```bash
fvm flutter pub get
docker compose up -d
```

3. Wczytanie katalogu polskich monet z lat 1995–dziś (~1000 typów: obiegowe, okolicznościowe, kolekcjonerskie). Najprościej z eksportu zapisanego w repozytorium (`backend/db/seed/coins.json`) – **bez konta na Numista i bez klucza API**. Skrypt tworzy tabele przez migracje i robi upsert po `numistaId`, więc można go uruchamiać wielokrotnie:

```bash
cd backend && fvm dart run bin/import_coins.dart --from-file db/seed/coins.json
```

Alternatywnie import prosto z Numista API (wymaga `NUMISTA_API_KEY`; odpowiedzi API są cache'owane w `backend/.cache/numista/`, więc ponowne uruchomienie nie zużywa limitu zapytań), a potem odświeżenie pliku eksportu z bazy:

```bash
cd backend && fvm dart run bin/import_coins.dart --limit 5   # szybki test
cd backend && fvm dart run bin/import_coins.dart             # pełny import z API
cd backend && fvm dart run bin/export_coins.dart             # baza → db/seed/coins.json
```

Zdjęcia monet nie są w eksporcie – aplikacja wczytuje je bezpośrednio z serwerów Numista (klucz nie jest do tego potrzebny).

4. Serwer API (przy starcie sam wykonuje migracje, domyślnie port 8080, zmienna `PORT`):

```bash
cd backend && fvm dart run bin/server.dart
```

5. Aplikacja:

```bash
cd app && fvm flutter run -d web-server --web-port 5000 --release
```

`web-server` tylko uruchamia serwer, bez otwierania przeglądarki – aplikację otwórz sam w dowolnej przeglądarce pod adresem http://localhost:5000. Polecamy flagę `--release`: budowanie trwa trochę dłużej, ale strona nie jest obciążona narzędziami deweloperskimi, więc ładuje się od razu i działa płynnie (w trybie debug pierwsze wejście trwa kilka sekund, a interfejs lekko się przycina). Bez `--release` działa hot reload, przydatny przy pracy nad kodem.

### Testy i analiza

```bash
cd backend && fvm dart analyze && fvm dart test
cd shared  && fvm dart analyze && fvm dart test
cd app     && fvm flutter analyze && fvm flutter test
```

Testy backendu działają na fake'owych repozytoriach, więc nie potrzebują bazy. Lint `public_member_api_docs` wymusza komentarze `///` przy publicznym API.

## API (backend)

**Pełna dokumentacja: specyfikacja OpenAPI 3.1 w [backend/openapi.yaml](backend/openapi.yaml).** Uruchomiony serwer serwuje ją pod http://localhost:8080/openapi.yaml i jako interaktywną stronę Swagger UI pod **http://localhost:8080/docs**. Strona zawiera opis każdego endpointu, parametrów, schematów DTO, kodów odpowiedzi i przykładów, a także przycisk „Try it out”. Żeby wywołać endpointy `/me/*`, kliknij **Authorize** i wklej `token` z odpowiedzi `POST /auth/register` lub `/auth/login`. Zgodność specyfikacji z kodem pilnuje test `backend/test/openapi_test.dart`: zbiór tras musi być identyczny z routerem, każda operacja musi trafiać w istniejącą trasę i zwracać udokumentowany kod, każdy `$ref` musi się rozwiązywać, a każdy przykład musi przejść przez `fromJson` → `toJson` odpowiedniego DTO z `shared/` bez zmian.

Skrót: JSON w camelCase, błędy mają kształt `{"message": "...", "fieldErrors": {...}}`. Endpointy `/me/*` wymagają nagłówka `Authorization: Bearer <token>` (401 bez niego). Zasady kontraktu: [backend/CLAUDE.md](backend/CLAUDE.md).

| Metoda i ścieżka | Opis | Kody |
|---|---|---|
| `POST /auth/register` | rejestracja, zwraca token i użytkownika | 201 · 400 · 409 |
| `POST /auth/login` | logowanie (limit 5 prób/min na IP+email) | 200 · 400 · 401 · 429 |
| `GET /auth/me` | zalogowany użytkownik | 200 · 401 |
| `GET /coins` | katalog: `q`, `type`, `series`, `composition`, `faceValue`, `minYear`, `maxYear`, `sort`, `order`, `page`, `pageSize`; z tokenem także `ownedQuantity` | 200 · 400 |
| `GET /coins/filters` | wartości do filtrów | 200 |
| `GET /coins/{id}` | szczegóły monety (z tokenem także `myItems`) | 200 · 400 · 404 |
| `GET /me/collection` | własne monety z sumami; dodatkowe sortowanie `acquiredOn`, `pricePaid`, `quantity` | 200 · 400 · 401 |
| `GET /me/collection/stats` | liczba monet, sztuk, suma wydatków, ukończone serie | 200 · 401 |
| `GET /me/collection/items?coinId=` | wpisy kolekcji | 200 · 400 · 401 |
| `POST /me/collection/items` | dodanie wpisu | 201 (+`Location`) · 400 · 401 · 404 |
| `PUT /me/collection/items/{id}` | zmiana wpisu | 200 · 400 · 401 · 403 · 404 |
| `DELETE /me/collection/items/{id}` | usunięcie wpisu | 204 · 401 · 403 · 404 |
| `GET /me/series` | postęp serii: `q`, `sort=progress\|name`, `scope=owned\|all` | 200 · 400 · 401 |
| `GET /me/series/coins` | monety serii: `name`, `status=missing\|owned\|all`, `page`, `pageSize` | 200 · 400 · 401 · 404 |

Publiczne odczyty katalogu są cache'owane (TTL w pamięci, `Cache-Control`, `ETag`/304), odpowiedzi `/me/*` i z tokenem mają `no-store`.

---

## Punktacja – status realizacji

Legenda: ✅ spełnione · 🟡 częściowo · ❌ brak

Kolumna **Gdzie / jak** wskazuje pliki, endpointy lub ekrany, które realizują dany punkt – tak, żeby dało się go szybko zweryfikować.

**Podsumowanie:** 100 / 100 pkt spełnionych (stan na 2026-12-16)

### Frontend (30 pkt)

| #   | Kryterium                                                        | Pkt | Status | Gdzie / jak |
|-----|------------------------------------------------------------------|----:|:------:|-------------|
| F1.1 | Intuicyjny UI – czytelny układ strony                           | 2 | ✅ | Wszystkie ekrany gotowe: Series (`features/series/ui/series_screen.dart`: lista z paskami postępu i szczegół z przełącznikiem Missing / Owned / All), My collection (`features/collection/ui/collection_screen.dart`, statystyki w `widgets/collection_stats.dart`), Catalog (`features/catalog/ui/catalog_screen.dart`, `core/ui/coin_browser.dart`: wyszukiwarka, filtry, sortowanie, siatka, paginacja) i Coin detail (`features/coin_detail/`), Sign in / Register / Account |
| F1.2 | Intuicyjny UI – spójna kolorystyka i design                     | 2 | ✅ | Motyw M3 jasny/ciemny z jednego seeda, tylko role `ColorScheme` (`app/lib/src/core/theme.dart`, `themeMode: system` w `app.dart`), cele dotykowe ≥48dp, te same komponenty M3 na wszystkich ekranach (karty, chipy, `SegmentedButton`, `LinearProgressIndicator`), bez gradientów i własnych kolorów |
| F1.3 | Intuicyjny UI – łatwa nawigacja                                 | 2 | ✅ | Cztery zakładki Catalog / My collection / Series / Account (Sign in) z zachowaniem stanu (`StatefulShellRoute` w `core/router.dart`, `core/ui/app_shell.dart`), guard dla gości: `/account` przekierowuje na `/login?from=`, a zakładki My collection i Series zostają wybrane i pokazują zaproszenie „Sign in” / „Register” z powrotem pod ten sam URL (`SignInPrompt` w `core/ui/async_states.dart`); testy `test/core/router_test.dart`. Szczegół monety z przyciskiem Back i linkiem serii do katalogu (`/?series=…`), pełne URL-e (`usePathUrlStrategy`). Ekrany Sign in / Register / Account (`features/auth/ui/`), powrót pod `?from=` po zalogowaniu, zakładka „Sign in” zmienia się w „Account”; sprawdzone w przeglądarce |
| F2.1 | Responsywność – urządzenia mobilne                              | 3 | ✅ | Breakpointy M3 i tokeny (`core/ui/layout_tokens.dart`), `NavigationBar` poniżej 600dp (`core/ui/adaptive_scaffold.dart`); testy `test/core/ui/`. Catalog i Coin detail: 1 kolumna, filtry w bottom sheecie, statystyki kolekcji w siatce 2×2 (bez przewijania w bok), sekcja „In my collection” zaraz pod faktami, przed opisami (opisy w `bodyLarge` do ok. 60 znaków na linię, `LayoutTokens.readingMaxWidth`), siatka kart rośnie płynnie, skala tekstu 200% bez overflow (`test/features/`); sprawdzone w przeglądarce przy 375px. Series: jeden panel (lista albo szczegół z Back), chipy zawijają się w wąskim panelu, test bez overflow przy 360…1700dp i skali 200% (`test/features/series_screen_test.dart`). Series sprawdzone na żywym backendzie w przeglądarce przy 375px (szczegół z Back, dolna nawigacja, dodawanie brakującej monety) |
| F2.2 | Responsywność – tablety i desktopy                              | 3 | ✅ | `NavigationRail` od 600dp, rozwinięta od 1200dp (`AdaptiveScaffold`); testy przy 599/600/1199/1200dp. Catalog: filtry w side sheecie (medium) i w stałym panelu 360/412dp (od expanded); Coin detail: dwa panele od expanded, tekst do 640dp; test układu przy 360…1700dp (`test/features/catalog_screen_test.dart`). Series: list-detail – lista w stałym panelu 360/412dp + szczegół od expanded, placeholder „Select a series”, ciągłość przy zmianie rozmiaru okna (wybrana seria w URL `/series/detail?name=…`), testy zmiany rozmiaru. Series sprawdzone na żywo na desktopie: dwa panele, dodanie monety odświeża postęp i listę w miejscu (3 / 44 → 4 / 44), zwężenie okna do telefonu zostawia otwartą serię z przyciskiem Back |
| F3.1 | Interakcje – obsługa formularzy                                 | 2 | ✅ | Formularz dodawania/edycji wpisu kolekcji (`CollectionItemDialog`: ilość, data z date pickerem, cena, notatki z licznikiem; pełnoekranowy na compact, dialog do 560dp od medium; `collection_item_form_view_model.dart`). Formularze Sign in i Register (`features/auth/ui/login_screen.dart`, `register_screen.dart`): `Form` + `TextFormField`, `AutofillHints`, przełącznik widoczności hasła, przycisk w stanie ładowania (blokada podwójnego wysłania), Enter wysyła, stan w `LoginViewModel` / `RegisterViewModel` (`auth_view_models.dart`); testy `test/features/auth_screens_test.dart`; sprawdzone na żywym backendzie |
| F3.2 | Interakcje – dynamiczne aktualizacje treści bez przeładowania   | 2 | ✅ | Wyszukiwanie (debounce 300 ms), filtry, sortowanie i paginacja katalogu odświeżają wyniki bez przeładowania strony, stan w URL (`/?q=…&type=…&sort=…&page=…`) przez `catalogPageProvider` (`features/catalog/ui/catalog_view_model.dart`); testy `test/features/catalog_screen_test.dart`; sprawdzone w przeglądarce |
| F3.3 | Interakcje – informacje zwrotne (błędy, potwierdzenia)          | 2 | ✅ | Stany loading (skeleton przy pierwszym ładowaniu; przy zmianie zapytania wyniki zostają na ekranie z `LinearProgressIndicator` – `RetainedAsyncBuilder`), empty („No coins match your filters” + Clear filters), error (komunikat + Retry) w `core/ui/async_states.dart` i `coin_browser.dart`; 404 „Coin not found”; SnackBary „Welcome, …” i „Signed out”, komunikaty 401 / 429 / 409 / braku połączenia w formularzach (`auth_form_state.dart`). Dialog „Delete this entry?” przy usuwaniu, SnackBary „Added to your collection”, „Entry updated”, „Entry deleted” z akcją Undo oraz błędy zapisu w formularzu (`coin_detail/ui/widgets/collection_section.dart`) |
| F4.1 | Dane z backendu – poprawne wyświetlanie danych z serwera        | 3 | ✅ | Katalog (`GET /coins`, `/coins/filters`) i szczegóły (`GET /coins/{id}`) przez `CatalogRepository` na DTO z `shared/` (`Page`, `CatalogCoin`, `CatalogFilters`, `CoinDetail`); zdjęcia z Numista przez `<img>` (`core/ui/coin_image.dart`); sprawdzone na żywym backendzie i bazie, testy z `MockClient` |
| F4.2 | Dane z backendu – aktualizacja widoku po zmianach danych        | 3 | ✅ | Po dodaniu, edycji i usunięciu wpisu (także Undo) `CollectionActions.refreshViews()` (`features/collection/ui/collection_view_model.dart`) unieważnia providery szczegółów monety, katalogu (badge „Owned ×N”), listy kolekcji i statystyk – widoki odświeżają się w miejscu, bez przeładowania; testy `test/features/collection_flow_test.dart` („Views refresh after a change”); sprawdzone na żywym backendzie |
| F5.1 | Walidacja – sprawdzanie poprawności formatu danych              | 3 | ✅ | Walidatory z `shared/lib/src/validation/validators.dart` (`validateEmail`, `validatePassword`, `validateDisplayName`, `validateLoginPassword`) użyte w `validator:` pól Sign in / Register – te same reguły co na backendzie; powtórzenie hasła; zakres lat w filtrach katalogu (`core/ui/filter_panel.dart`); testy w `auth_screens_test.dart` |
| F5.2 | Walidacja – wyświetlanie komunikatów o błędach walidacji        | 3 | ✅ | Komunikaty przy polach (`autovalidateMode: onUserInteraction`, wymuszone na submit), błędy serwera z `ApiError.fieldErrors` pokazywane przy właściwym polu przez `forceErrorText` i czyszczone przy edycji, 409 „Email is already registered” przy polu email; wymagania hasła widoczne od początku jako helper text pola Password w Register, błąd zakresu lat w filtrach jako `errorText` pola „To”; sprawdzone w przeglądarce i testami |

### Backend (30 pkt)

| #   | Kryterium                                                        | Pkt | Status | Gdzie / jak |
|-----|------------------------------------------------------------------|----:|:------:|-------------|
| B1.1 | Logika biznesowa – poprawna realizacja głównych funkcjonalności | 3 | ✅ | Katalog z wyszukiwaniem/filtrami (`GET /coins`), kolekcja użytkownika: wpisy, widok z sumami i statystyki (`/me/collection*`, `features/collection/`), `ownedQuantity` i `myItems` w katalogu, postęp serii i brakujące monety (`GET /me/series`, `GET /me/series/coins`, `features/series/`); sprawdzone na żywej bazie |
| B1.2 | Logika biznesowa – obsługa przypadków brzegowych                | 3 | ✅ | Walidacja wspólna z frontendem (`shared/lib/src/validation/validators.dart`) zbierająca błędy wszystkich pól; reguły w `CollectionService`: data nie z przyszłości i nie wcześniej niż `min_year` monety, 404 dla nieistniejącej monety/wpisu, 403 dla cudzego wpisu, 409 przy zajętym emailu (też przy wyścigu – unikalny indeks), 400 przy złym JSON/typie pola/`minYear > maxYear`, 413 przy za dużym body; testy `backend/test/collection_test.dart` |
| B2.1 | Zapytania – obsługa GET, POST, PUT, DELETE                      | 3 | ✅ | `GET /coins*`, `GET /me/collection*`, `POST /me/collection/items`, `PUT` i `DELETE /me/collection/items/{id}`, `POST /auth/*` – `features/*/…_controller.dart`; sprawdzone na żywej bazie |
| B2.2 | Zapytania – odpowiednie kody HTTP                               | 3 | ✅ | 200/201 (+`Location`)/204/400/401/403/404/409/413/429/500 – wyjątki w `core/http/api_exception.dart`, mapowanie w `errorHandler`; każdy kod pokryty testem w `backend/test/` (`app_test`, `auth_test`, `collection_test`) |
| B3.1 | Baza danych – poprawne zapytania                                | 3 | ✅ | Migracje `backend/db/migrations/` (001–004), wyłącznie parametryzowane zapytania w `PostgresCoinRepository`, `PostgresUserRepository`, `PostgresCollectionRepository`; transakcje migracji; sprawdzone na żywej bazie |
| B3.2 | Baza danych – efektywne zarządzanie połączeniami (np. pula)     | 3 | ✅ | Jedna pula `Pool` tworzona raz w `bin/server.dart` (`createPool`, `POSTGRES_POOL_SIZE`), zamykana przy SIGINT; sprawdzone na żywej bazie |
| B4.1 | Bezpieczeństwo – uwierzytelnianie i autoryzacja                 | 3 | ✅ | `POST /auth/register`, `POST /auth/login`, `GET /auth/me` (`features/auth/`); hasła bcrypt cost 12, JWT HS256 7 dni, `authMiddleware` + `requireAuth` (401), limiter 5 prób/min (429), 403 przy cudzym wpisie kolekcji (`CollectionService`); testy `auth_test.dart`, `collection_test.dart`, sprawdzone na żywej bazie |
| B4.2 | Bezpieczeństwo – ochrona przed SQL Injection, XSS itp.          | 3 | ✅ | `Sql.named` + whitelista kolumn sortowania i escapowanie `ILIKE` w `PostgresCoinRepository`; walidacja `CoinQuery` w `shared`; nagłówki bezpieczeństwa, CORS, limit body 64 KB w `core/http/middleware.dart`; dane użytkownika (`/auth/*`, `/me/collection/items`) tylko przez zapytania parametryzowane i walidację z `shared`, 403 przy cudzych wpisach; notatki użytkownika i opisy Numista frontend wyświetla wyłącznie jako zwykły tekst (`Text`), nigdy jako HTML |
| B5.1 | Wydajność – efektywne przetwarzanie zapytań                     | 3 | ✅ | Filtrowanie, sortowanie, paginacja i total (`COUNT(*) OVER()`) w SQL; brak N+1: `ownedQuantity` przez jeden `LEFT JOIN` na agregat, sumy kolekcji jednym `GROUP BY`; indeksy `004_search_indexes.sql`, `003` (`user_id, coin_id`); sprawdzone na żywej bazie |
| B5.2 | Wydajność – implementacja cachowania                            | 3 | ✅ | `TtlCache` (TTL + LRU) w `backend/lib/src/core/cache/ttl_cache.dart`; używany w `CoinService` (lista 5 min, szczegóły 5 min, `/coins/filters` 10 min); `Cache-Control` + `ETag` + 304 w `publicCache` (`core/http/middleware.dart`); testy `backend/test/cache_test.dart`; 304 sprawdzone na żywym serwerze |

### Dodatkowe kryteria (40 pkt)

| #   | Kryterium                                                        | Pkt | Status | Gdzie / jak |
|-----|------------------------------------------------------------------|----:|:------:|-------------|
| D1.1 | Innowacyjność – oryginalne podejście do tematu                  | 5 | ✅ | Postęp kompletowania serii z listą brakujących monet: backend (`GET /me/series`, `/me/series/coins`, sprawdzone na żywej bazie) i ekran Series (`features/series/`): pasek postępu „7 / 12 · 58%”, przełącznik Missing / Owned / All, wyszarzone brakujące monety z przyciskiem Add otwierającym dialog wpisu, odświeżanie postępu po dodaniu; testy `test/features/series_screen_test.dart` |
| D1.2 | Innowacyjność – nowoczesne technologie lub metody               | 5 | ✅ | Dart na całym stosie: workspace z paczką `shared/` używaną przez Flutter i `shelf`; Flutter 3.50 z `material_ui`, adaptacyjny layout Material 3 (5 breakpointów, szyna rozwijana, list-detail, side sheet), Riverpod 3, `go_router` ze stanem w URL (`usePathUrlStrategy`), skróty `/` i Ctrl+K (`core/ui/search_shortcuts.dart`), JWT + bcrypt, pula połączeń `postgres` 3, cache z `ETag`/304 |
| D2.1 | Kompletność – realizacja wszystkich zaplanowanych funkcjonalności | 5 | ✅ | Wszystkie pozycje z listy „Zaplanowane funkcjonalności” odhaczone, w tym eksport katalogu do `backend/db/seed/coins.json` (uruchomienie bez klucza Numista), obsługa klawiatury (Tab, Enter, Esc, `/`, Ctrl+K) i prawego kliknięcia na wpisie kolekcji (`features/coin_detail/ui/widgets/collection_section.dart`). Wszystkie ekrany sprawdzone na żywym backendzie i bazie |
| D2.2 | Kompletność – spójność całego rozwiązania                       | 5 | ✅ | Jeden kontrakt: DTO, `CoinQuery`, walidatory i reguły w `shared/` używane przez backend i frontend (te same komunikaty błędów po obu stronach), kody HTTP mapowane na komunikaty UI (`core/api/api_client.dart`), jednolity wygląd i zachowanie ekranów (`CoinBrowser` dla katalogu i kolekcji, wspólne stany loading / empty / error), README i CLAUDE.md zgodne z kodem, specyfikacja OpenAPI sprawdzana testem względem routera i DTO z `shared/` (`backend/test/openapi_test.dart`) |
| D3.1 | Jakość kodu – czytelność i przejrzystość                        | 4 | ✅ | Architektura MVVM feature-first (`app/lib/src/features/*/{data,ui}`), Controller → Service → Repository w backendzie, małe pliki (największy ok. 550 linii), nazwy i struktura opisane w CLAUDE.md, `dart analyze` / `flutter analyze` bez uwag, `dart format` |
| D3.2 | Jakość kodu – komentarze i dokumentacja                         | 3 | ✅ | Komentarze `///` przy całym publicznym API backendu, `shared/` i `app/` – wymusza je lint `public_member_api_docs` (+ `comment_references`) w `analysis_options.yaml` każdej paczki, analiza czysta; dokumentacja API w OpenAPI 3.1 (`backend/openapi.yaml`, Swagger UI pod `GET /docs`, spec pod `GET /openapi.yaml` – `features/docs/docs_controller.dart`) z opisami, schematami, kodami i przykładami, zgodność z kodem sprawdzana testem `backend/test/openapi_test.dart`; README: uruchomienie, endpointy, punktacja; `CLAUDE.md` z architekturą i zasadami |
| D3.3 | Jakość kodu – brak powtórzeń (DRY)                              | 3 | ✅ | DTO (`Coin`, `CatalogCoin`, `CoinDetail`, `CoinQuery`, `Page`, `CatalogFilters`, `ApiError`) w `shared/lib/src/models/`, używane przez backend i frontend (`CatalogRepository`, `CoinQuery` buduje URL katalogu i zapytania do API); `CoinQuery` ma `==`/`hashCode` jako klucz providera. Frontend używa też DTO kolekcji i serii (`CollectionItem`, `CollectionEntry`, `CollectionStats`, `SeriesProgress`) i walidatorów (`validateEmail`, `validateQuantity`, `parsePriceToMinor`…); jeden `CoinBrowser` dla katalogu i kolekcji, jeden `CollectionItemDialog` dla dodawania z monety i z serii |
| D4   | Zgodność z najlepszymi praktykami programistycznymi             | 10 | ✅ | Warstwy Controller → Service → Repository z wstrzykiwaniem zależności, parametryzowane SQL, hasła bcrypt + JWT, sekrety w `.env` (w `.gitignore`), pula połączeń, migracje, `dart analyze` bez uwag, testy backendu i `shared`; frontend: MVVM feature-first z Riverpod (View → ViewModel → Repository → `ApiClient`), wstrzykiwanie zależności przez providery, ViewModele i repozytoria testowane na fake'owym API (`app/test/`, ok. 190 testów: jednostkowe, widżetów, zmiana rozmiaru okna, skala tekstu 200%, klawiatura i mysz), dostępność (cele ≥48dp, `Semantics`, focus i skróty), stan w URL, brak surowych wyjątków w UI |

### Zaplanowane funkcjonalności

Lista funkcjonalności, względem której oceniana jest kompletność (D2.1). Uzupełniać przy planowaniu, odhaczać po realizacji.

- [x] Import katalogu polskich monet z Numista API do bazy (`backend/bin/import_coins.dart`) – z typem monety (`CoinType`: obiegowa / okolicznościowa / kolekcjonerska), serią, miniaturami i autorstwem zdjęć
- [x] Eksport katalogu z bazy do pliku w repozytorium (`backend/bin/export_coins.dart` → `backend/db/seed/coins.json`) i wczytanie go bez klucza Numista (`import_coins.dart --from-file`); format w `features/coins/coin_seed.dart`, test `backend/test/coin_seed_test.dart`
- [x] Przeglądanie katalogu z wyszukiwaniem, filtrowaniem, sortowaniem i paginacją (`GET /coins`, `/coins/filters`; ekran Catalog, stan w URL)
- [x] Szczegóły monety (`GET /coins/{id}`; ekran Coin detail, sekcja „In my collection” na razie tylko do odczytu – edycja w E4)
- [x] Rejestracja i logowanie (JWT, hasła bcrypt; `POST /auth/register`, `POST /auth/login`, `GET /auth/me`; ekrany Sign in / Register / Account, sesja w `SharedPreferences`, guard w routerze)
- [x] Kolekcja użytkownika – dodawanie, edycja i usuwanie wpisów: ilość, data zdobycia, cena, notatka (`/me/collection/items`; dialog wpisu na ekranie Coin detail, usuwanie z potwierdzeniem i Undo)
- [x] Przeglądanie własnej kolekcji z filtrami, sortowaniem i statystykami (`GET /me/collection`, `/me/collection/stats`; ekran My collection)
- [x] Postęp serii (% posiadanych) z listą brakujących monet (`GET /me/series`, `/me/series/coins`; ekran Series z dodawaniem brakujących monet)
- [x] Responsywny layout Material 3 (compact → extra-large: pasek / szyna nawigacyjna, układy feed i list-detail): nawigacja adaptacyjna, tokeny, motyw, Catalog i My collection (feed + panel filtrów), Coin detail (dwa panele), Series (list-detail)
- [x] Dokumentacja API: specyfikacja OpenAPI 3.1 (`backend/openapi.yaml`) serwowana pod `GET /openapi.yaml` i interaktywny Swagger UI pod `GET /docs` (Authorize z JWT, „Try it out”), zgodność z kodem sprawdzana testem `backend/test/openapi_test.dart`
