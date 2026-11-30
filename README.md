# RackAI

**Empowering India's artisans. Connecting craft to commerce.**

RackAI is a mobile marketplace that connects traditional Indian artisans directly with buyers and bulk B2B buyers — preserving heritage crafts while building sustainable livelihoods.

---

## What is RackAI?

India's artisan communities have carried centuries of craft traditions — block printing from Rajasthan, bamboo work from the Northeast, Banarasi silk weaving, terracotta pottery, and hundreds more. RackAI bridges the gap between these skilled creators and the world that values their work.

- **Artisans** get a digital storefront to showcase their craft, tell their story, and receive orders
- **Buyers** discover authentic handcrafted products from verified artisans across India
- **B2B buyers** source bulk orders directly from artisan clusters with AI-powered matching

---

## Features

### For Artisans
- AI-powered product listing — just speak or snap a photo
- Digital storefront with craft story and product catalog
- Direct orders from buyers with real-time tracking
- Voice-first experience in Hindi and English

### For Buyers
- Browse authentic handcrafted products by craft, region, or material
- Direct checkout with secure payments
- Track orders from artisan to doorstep

### For B2B Buyers
- Post bulk requirements and get AI-matched with the best artisans
- Compare artisan profiles, capacity, and pricing
- Regional artisan discovery — find makers near your city
- End-to-end enquiry and order management

---

## Tech Stack

| Layer | Technology |
|-------|-----------|
| Mobile | Flutter (Dart) |
| Backend | FastAPI (Python) |
| Database | PostgreSQL (SQLAlchemy 2.0 + Alembic) |
| AI | Groq LLM for matching & pricing |
| Auth | JWT (Argon2 password hashing) |
| Storage | Local filesystem uploads |

---

## Project Structure

```
hastkala/
├── mobile/          # Flutter mobile app
│   ├── .env             # Frontend env — change BACKEND_IP here (not committed)
│   └── lib/
│       ├── core/        # Models, services, helpers, localization
│       ├── features/    # Screen modules (auth, b2b, catalog, etc.)
│       └── app/         # Router, theme, entry point
├── backend/         # FastAPI backend
│   ├── .env             # Backend env — DB/JWT/keys live here (not committed)
│   └── app/
│       ├── api/         # API endpoints
│       └── services/    # Business logic
```

---

## Getting Started

### Prerequisites
- Flutter 3.x
- Python 3.11+
- PostgreSQL 14+ (local DB)

### Mobile App
```bash
cd mobile
flutter pub get
flutter run
```

### Backend
```bash
cd backend
python -m venv .venv
.venv\Scripts\activate      # Windows
source .venv/bin/activate   # macOS/Linux
pip install -r requirements.txt
uvicorn app.main:app --reload
```

---

## Environment Setup

There are exactly two `.env` files:

| File | Purpose |
|------|---------|
| `mobile/.env` | Frontend — `API_MODE` (local/prod), `BACKEND_URL` (Render), `BACKEND_IP` |
| `backend/.env` | Backend — PostgreSQL + JWT + API keys |

`backend/.env` is always loaded from `backend/`, so uvicorn works from any folder.

Create a `.env` file in the `backend/` directory:

```
DATABASE_URL=postgresql+psycopg://postgres:postgres@localhost:5432/hastkala
JWT_SECRET_KEY=change-me
```

---

## Supported Crafts

Terracotta · Block Printing · Handloom & Silk · Bamboo & Cane · Woodcarving · Metalwork · Lacquerware · Papier-mâché · Leather Craft · Natural Dye Textiles

---

## Our Mission

RackAI exists to ensure that every artisan — regardless of location or technology access — can reach a global audience while preserving the authenticity and soul of Indian handcraft.

**Every product tells a story. Every purchase sustains a tradition.**

---

 
