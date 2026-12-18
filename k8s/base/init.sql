CREATE TABLE modules (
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

CREATE TABLE inquiries (
  id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name VARCHAR(100) NOT NULL,
  email VARCHAR(254) NOT NULL,
  message TEXT NOT NULL,
  module_id INTEGER REFERENCES modules(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

INSERT INTO modules
  (slug, title, category, description, audience, duration, level, symbol, curriculum, benefits, sort_order)
VALUES
  (
    'mathematiques', 'MathÃ©matiques', 'Soutien scolaire',
    'Reprenez confiance, comprenez chaque notion et adoptez des mÃ©thodes efficaces pour rÃ©ussir vos contrÃ´les, examens et concours.',
    'CollÃ©giens & lycÃ©ens', 'Selon vos objectifs', 'DÃ©butant Ã  avancÃ©', 'âˆ‘',
    '[{"title":"Les fondamentaux","description":"Calcul, fractions, puissances, prioritÃ©s opÃ©ratoires et nombres relatifs."},{"title":"AlgÃ¨bre et fonctions","description":"Ã‰quations, inÃ©quations, expressions littÃ©rales, fonctions et reprÃ©sentations graphiques."},{"title":"GÃ©omÃ©trie et mesures","description":"Figures, transformations, thÃ©orÃ¨mes, trigonomÃ©trie, volumes et grandeurs."},{"title":"MÃ©thode et prÃ©paration","description":"Organisation du raisonnement, rÃ©solution de problÃ¨mes et entraÃ®nement aux examens."}]',
    '[{"title":"Diagnostic initial","description":"Nous identifions vos difficultÃ©s prÃ©cises."},{"title":"Progression visible","description":"Des objectifs courts pour mesurer vos progrÃ¨s."},{"title":"Confiance durable","description":"Une mÃ©thodologie applicable seul."}]',
    1
  ),
  (
    'francais', 'FranÃ§ais', 'Soutien scolaire',
    'Renforcez vos bases, dÃ©veloppez votre esprit critique et rÃ©digez des textes clairs, structurÃ©s et convaincants.',
    'CollÃ©giens & lycÃ©ens', 'Selon vos objectifs', 'Tous niveaux', 'Aa',
    '[{"title":"MaÃ®triser la langue","description":"Orthographe, grammaire, conjugaison, vocabulaire et syntaxe."},{"title":"Lire et comprendre","description":"Identifier les informations, analyser un texte et interprÃ©ter les intentions de lâ€™auteur."},{"title":"AmÃ©liorer lâ€™Ã©criture","description":"Organiser ses idÃ©es, construire des paragraphes, argumenter et employer un registre adaptÃ©."},{"title":"RÃ©ussir les examens","description":"PrÃ©paration aux travaux Ã©crits, commentaires, dissertations et Ã©preuves orales."}]',
    '[{"title":"Langage prÃ©cis","description":"Exprimez vos idÃ©es sans ambiguÃ¯tÃ©."},{"title":"Lecture active","description":"Comprenez les textes en profondeur."},{"title":"Ã‰criture structurÃ©e","description":"Produisez des textes clairs et cohÃ©rents."}]',
    2
  ),
  (
    'physique-chimie', 'Physique-Chimie', 'Soutien scolaire',
    'Comprenez les phÃ©nomÃ¨nes qui vous entourent, maÃ®trisez les modÃ¨les scientifiques et progressez dans les exercices et les TP.',
    'CollÃ©giens & lycÃ©ens', 'Selon vos objectifs', 'Tous niveaux', 'âš—',
    '[{"title":"MÃ©canique et Ã©nergie","description":"Mouvements, forces, Ã©nergie, puissance et interactions fondamentales."},{"title":"Ã‰lectricitÃ© et ondes","description":"Circuits Ã©lectriques, tensions, intensitÃ©, rÃ©sistances, sons et lumiÃ¨res."},{"title":"Chimie et transformations","description":"Atomes, molÃ©cules, rÃ©actions chimiques, solutions et concentrations."},{"title":"ExpÃ©rience et raisonnement","description":"Exploitation de donnÃ©es, protocole expÃ©rimental et rÃ©daction scientifique."}]',
    '[{"title":"Concret","description":"Reliez chaque formule Ã  un phÃ©nomÃ¨ne rÃ©el."},{"title":"Calcul maÃ®trisÃ©","description":"Utilisez les unitÃ©s avec mÃ©thode."},{"title":"Autonomie","description":"Adoptez une mÃ©thode fiable pour rÃ©soudre les exercices."}]',
    3
  ),
  (
    'reseaux', 'Administration rÃ©seau', 'Formation informatique',
    'Apprenez Ã  concevoir, dÃ©ployer et sÃ©curiser les infrastructures qui font communiquer les systÃ¨mes et les utilisateurs.',
    'Adultes & dÃ©butants motivÃ©s', 'Selon vos objectifs', 'Bases informatiques recommandÃ©es', 'âŒ˜',
    '[{"title":"Fondamentaux rÃ©seaux","description":"ModÃ¨les OSI/TCP-IP, adressage, sous-rÃ©seaux, commutation et routage."},{"title":"Services dâ€™entreprise","description":"DNS, DHCP, partage de fichiers, virtualisation et administration centralisÃ©e."},{"title":"SÃ©curitÃ© informatique","description":"Gestion des droits, pare-feu, sauvegardes, mises Ã  jour et bonnes pratiques."},{"title":"Supervision et dÃ©pannage","description":"Analyse du trafic, journaux, diagnostics et rÃ©solution mÃ©thodique des incidents."}]',
    '[{"title":"Projets rÃ©els","description":"Travaillez sur des scÃ©narios reprÃ©sentatifs."},{"title":"Mise en pratique","description":"Administrez avec des outils adaptÃ©s."},{"title":"RÃ©flexe sÃ©curitÃ©","description":"Appliquez les bonnes pratiques dÃ¨s le dÃ©part."}]',
    4
  ),
  (
    'developpement', 'DÃ©veloppement dâ€™applications', 'Formation informatique',
    'Passez de lâ€™idÃ©e Ã  une application fonctionnelle grÃ¢ce Ã  des projets guidÃ©s, des bases solides et une pratique rÃ©guliÃ¨re du code.',
    'DÃ©butants & personnes en reconversion', 'Selon vos objectifs', 'Aucun prÃ©requis', '</>',
    '[{"title":"Logique et langage","description":"Variables, conditions, boucles, fonctions, types et structures de donnÃ©es."},{"title":"Interfaces utilisateur","description":"HTML, CSS, design adaptatif, accessibilitÃ© et interactions dynamiques."},{"title":"DonnÃ©es et services","description":"Manipulation des donnÃ©es, API, stockage et gestion des erreurs."},{"title":"Projet professionnel","description":"Organisation du code, tests, documentation, dÃ©ploiement et prÃ©sentation."}]',
    '[{"title":"Apprendre en codant","description":"Construisez des fonctionnalitÃ©s rÃ©elles."},{"title":"Projet concret","description":"Terminez avec une application prÃ©sentable."},{"title":"Bonnes pratiques","description":"Structurez et vÃ©rifiez votre code."}]',
    5
  );


