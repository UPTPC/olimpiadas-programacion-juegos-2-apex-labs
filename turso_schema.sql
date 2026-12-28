-- APEX VELOCITY: GRAND PRIX — Esquema de Base de Datos Turso (libSQL / SQLite)
-- Esta tabla también se crea automáticamente desde el juego al conectarse a Turso.

CREATE TABLE IF NOT EXISTS players (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    username TEXT UNIQUE NOT NULL,
    password_hash TEXT NOT NULL,
    cash INTEGER DEFAULT 15000,
    gold INTEGER DEFAULT 120,
    races_played INTEGER DEFAULT 0,
    best_lap_sec REAL DEFAULT 0.0,
    platform TEXT DEFAULT 'unknown',
    created_at TEXT DEFAULT CURRENT_TIMESTAMP,
    last_login TEXT DEFAULT CURRENT_TIMESTAMP
);

-- Consulta rápida para ver todos los jugadores registrados y su actividad:
-- SELECT id, username, platform, cash, gold, races_played, best_lap_sec, created_at, last_login
-- FROM players
-- ORDER BY created_at DESC;
