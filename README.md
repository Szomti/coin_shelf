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

Skopiuj `.env.example` do `.env` i uzupełnij wartości (w tym `NUMISTA_API_KEY` – darmowy klucz z https://en.numista.com/api/).

```bash
docker compose up -d
```

Import katalogu polskich monet z lat 1995–dziś (~1000 typów: obiegowe, okolicznościowe, kolekcjonerskie) z Numista API (tworzy tabelę `coins` przez migracje i robi upsert; odpowiedzi API są cache'owane w `backend/.cache/numista/`, więc ponowne uruchomienie nie zużywa limitu zapytań):

```bash
cd backend && fvm dart run bin/import_coins.dart --limit 5   # szybki test
cd backend && fvm dart run bin/import_coins.dart             # pełny import
```

```bash
cd backend && fvm dart run bin/server.dart
```

```bash
cd app && fvm flutter run -d chrome
```

---

## Punktacja – status realizacji

Legenda: ✅ spełnione · 🟡 częściowo · ❌ brak

Kolumna **Gdzie / jak** wskazuje pliki, endpointy lub ekrany, które realizują dany punkt – tak, żeby dało się go szybko zweryfikować.

**Podsumowanie:** 27 / 100 pkt spełnionych (stan na 2026-11-22)

### Frontend (30 pkt)

| #   | Kryterium                                                        | Pkt | Status | Gdzie / jak |
|-----|------------------------------------------------------------------|----:|:------:|-------------|
| F1.1 | Intuicyjny UI – czytelny układ strony                           | 2 | ❌ | |
| F1.2 | Intuicyjny UI – spójna kolorystyka i design                     | 2 | ❌ | |
| F1.3 | Intuicyjny UI – łatwa nawigacja                                 | 2 | ❌ | |
| F2.1 | Responsywność – urządzenia mobilne                              | 3 | ❌ | |
| F2.2 | Responsywność – tablety i desktopy                              | 3 | ❌ | |
| F3.1 | Interakcje – obsługa formularzy                                 | 2 | ❌ | |
| F3.2 | Interakcje – dynamiczne aktualizacje treści bez przeładowania   | 2 | ❌ | |
| F3.3 | Interakcje – informacje zwrotne (błędy, potwierdzenia)          | 2 | ❌ | |
| F4.1 | Dane z backendu – poprawne wyświetlanie danych z serwera        | 3 | ❌ | |
| F4.2 | Dane z backendu – aktualizacja widoku po zmianach danych        | 3 | ❌ | |
| F5.1 | Walidacja – sprawdzanie poprawności formatu danych              | 3 | ❌ | |
| F5.2 | Walidacja – wyświetlanie komunikatów o błędach walidacji        | 3 | ❌ | |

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
| B4.2 | Bezpieczeństwo – ochrona przed SQL Injection, XSS itp.          | 3 | 🟡 | `Sql.named` + whitelista kolumn sortowania i escapowanie `ILIKE` w `PostgresCoinRepository`; walidacja `CoinQuery` w `shared`; nagłówki bezpieczeństwa, CORS, limit body 64 KB w `core/http/middleware.dart`. Brak jeszcze auth/zapisu danych użytkownika |
| B5.1 | Wydajność – efektywne przetwarzanie zapytań                     | 3 | ✅ | Filtrowanie, sortowanie, paginacja i total (`COUNT(*) OVER()`) w SQL; brak N+1: `ownedQuantity` przez jeden `LEFT JOIN` na agregat, sumy kolekcji jednym `GROUP BY`; indeksy `004_search_indexes.sql`, `003` (`user_id, coin_id`); sprawdzone na żywej bazie |
| B5.2 | Wydajność – implementacja cachowania                            | 3 | ✅ | `TtlCache` (TTL + LRU) w `backend/lib/src/core/cache/ttl_cache.dart`; używany w `CoinService` (lista 5 min, szczegóły 5 min, `/coins/filters` 10 min); `Cache-Control` + `ETag` + 304 w `publicCache` (`core/http/middleware.dart`); testy `backend/test/cache_test.dart`; 304 sprawdzone na żywym serwerze |

### Dodatkowe kryteria (40 pkt)

| #   | Kryterium                                                        | Pkt | Status | Gdzie / jak |
|-----|------------------------------------------------------------------|----:|:------:|-------------|
| D1.1 | Innowacyjność – oryginalne podejście do tematu                  | 5 | 🟡 | Oryginalny element: postęp kompletowania serii z listą brakujących monet (`/me/series`, `/me/series/coins`). Brakuje ekranów we froncie |
| D1.2 | Innowacyjność – nowoczesne technologie lub metody               | 5 | ❌ | |
| D2.1 | Kompletność – realizacja wszystkich zaplanowanych funkcjonalności | 5 | ❌ | |
| D2.2 | Kompletność – spójność całego rozwiązania                       | 5 | ❌ | |
| D3.1 | Jakość kodu – czytelność i przejrzystość                        | 4 | ❌ | |
| D3.2 | Jakość kodu – komentarze i dokumentacja                         | 3 | ❌ | |
| D3.3 | Jakość kodu – brak powtórzeń (DRY)                              | 3 | 🟡 | DTO (`Coin`, `CatalogCoin`, `CoinDetail`, `CoinQuery`, `Page`, `CatalogFilters`, `ApiError`) w `shared/lib/src/models/`, używane przez backend; frontend jeszcze ich nie używa |
| D4   | Zgodność z najlepszymi praktykami programistycznymi             | 10 | ❌ | |

### Zaplanowane funkcjonalności

Lista funkcjonalności, względem której oceniana jest kompletność (D2.1). Uzupełniać przy planowaniu, odhaczać po realizacji.

- [x] Import katalogu polskich monet z Numista API do bazy (`backend/bin/import_coins.dart`) – z typem monety (`CoinType`: obiegowa / okolicznościowa / kolekcjonerska), serią, miniaturami i autorstwem zdjęć
- [ ] Przeglądanie katalogu z wyszukiwaniem, filtrowaniem, sortowaniem i paginacją (`GET /coins`, `/coins/filters` – backend gotowy (E1), brak ekranu Catalog)
- [ ] Szczegóły monety (`GET /coins/{id}` – backend gotowy (E1), brak ekranu Coin detail)
- [ ] Rejestracja i logowanie (JWT, hasła bcrypt; `POST /auth/register`, `POST /auth/login`, `GET /auth/me` – backend gotowy (E3), brak ekranów)
- [ ] Kolekcja użytkownika – dodawanie, edycja i usuwanie wpisów: ilość, data zdobycia, cena, notatka (`/me/collection/items` – backend gotowy (E4), brak ekranów)
- [ ] Przeglądanie własnej kolekcji z filtrami, sortowaniem i statystykami (`GET /me/collection`, `/me/collection/stats` – backend gotowy (E4), brak ekranów)
- [ ] Postęp serii (% posiadanych) z listą brakujących monet (`GET /me/series`, `/me/series/coins` – backend gotowy (E5), brak ekranów)
- [ ] Responsywny layout Material 3 (compact → extra-large: pasek / szyna nawigacyjna, układy feed i list-detail)