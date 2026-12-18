CREATE TABLE IF NOT EXISTS modules (
  id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  slug VARCHAR(100) NOT NULL UNIQUE,
  title VARCHAR(160) NOT NULL,
  category VARCHAR(100) NOT NULL,
  description TEXT NOT NULL,
  audience VARCHAR(160) NOT NULL,
  duration VARCHAR(100) NOT NULL,
  level VARCHAR(100) NOT NULL,
  symbol VARCHAR(20) NOT NULL,
  curriculum JSONB NOT NULL DEFAULT '[]'::jsonb,
  benefits JSONB NOT NULL DEFAULT '[]'::jsonb,
  sort_order INTEGER NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS inquiries (
  id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name VARCHAR(100) NOT NULL,
  email VARCHAR(254) NOT NULL,
  message TEXT NOT NULL,
  module_id INTEGER REFERENCES modules(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

INSERT INTO modules (slug, title, category, description, audience, duration, level, symbol, curriculum, benefits, sort_order)
VALUES
('mathematiques', 'Mathématiques', 'Soutien scolaire', 'Reprenez confiance et progressez avec une méthode efficace.', 'Collégiens et lycéens', 'Selon vos objectifs', 'Tous niveaux', '∑', '[]', '[]', 1),
('francais', 'Français', 'Soutien scolaire', 'Renforcez vos bases et rédigez des textes clairs.', 'Collégiens et lycéens', 'Selon vos objectifs', 'Tous niveaux', 'Aa', '[]', '[]', 2),
('physique-chimie', 'Physique-Chimie', 'Soutien scolaire', 'Comprenez les phénomènes scientifiques et les exercices.', 'Collégiens et lycéens', 'Selon vos objectifs', 'Tous niveaux', '⚗', '[]', '[]', 3),
('reseaux', 'Administration réseau', 'Formation informatique', 'Concevez et sécurisez des infrastructures réseau.', 'Adultes et débutants motivés', 'Selon vos objectifs', 'Débutant', '⌘', '[]', '[]', 4),
('developpement', 'Développement d’applications', 'Formation informatique', 'Construisez une application fonctionnelle et déployable.', 'Débutants et personnes en reconversion', 'Selon vos objectifs', 'Débutant', '</>', '[]', '[]', 5)
ON CONFLICT (slug) DO NOTHING;
