-- GreenRide | TP 3 | PostgreSQL 17 | UTF-8
-- Version GreenRide_Studi_7_10 : tables au singulier, clés primaires id.
-- Dans DBeaver, utiliser une base de TP migrée et vide, sans transaction ouverte.
-- Exécuter le fichier comme script en mode auto-commit avec arrêt sur erreur.
-- A charge les données une seule fois. B et C peuvent ensuite être rejouées.
-- Les identités et dates reprennent l'extrait du TP. Coordonnées fictives.
-- Les prix, les notes et les lignes complémentaires sont des exemples.

-- Cas limites : Jules sans trajet, Nora sans réservation, trajet 3 sans réservation,
-- réservation 4 annulée. Les 3 véhicules de Studi appartiennent à 2 conducteurs.
-- Jules est donc sans véhicule, exception à la multiplicité UML 1..* du premier TP.
-- Pour respecter cette règle, décommenter l’INSERT facultatif ci-dessous.
-- Pas de TRUNCATE : le chargement refuse une base déjà remplie.

-- A. Jeu d'essai
BEGIN;
SET LOCAL search_path = public, pg_catalog;
LOCK TABLE conducteur, passager, vehicule, trajet, reservation IN SHARE ROW EXCLUSIVE MODE;
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM conducteur UNION ALL SELECT 1 FROM passager
             UNION ALL SELECT 1 FROM vehicule UNION ALL SELECT 1 FROM trajet
             UNION ALL SELECT 1 FROM reservation) THEN
    RAISE EXCEPTION 'Base non vide. Aucun chargement. Si le jeu existe, exécuter B et C uniquement.';
  END IF;
END $$;

INSERT INTO conducteur (id, nom, prenom, email, telephone, date_inscription, note_moyenne) VALUES
  (1,'Dupont','Camille','camille@example.org','0600000001','2025-09-15',4.8),
  (2,'Nguyen','Linh','linh@example.org','0600000002','2025-10-02',4.6),
  (3,'Bernard','Jules','jules@example.org',NULL,'2026-03-01',0);

-- Linh est aussi passagère sur le trajet 1 de Camille (réservation annulée).
INSERT INTO passager (id, nom, prenom, email, telephone, date_inscription) VALUES
  (3,'Martin','Saïd','said@example.org','0600000003','2025-11-20'),
  (4,'Kowalski','Anna','anna@example.org',NULL,'2026-01-05'),
  (5,'Nguyen','Linh','linh@example.org','0600000002','2026-01-10'),
  (6,'Petit','Nora','nora@example.org',NULL,'2026-02-01');

INSERT INTO vehicule (id, conducteur_id, marque, modele, immatriculation, nb_places, critair) VALUES
  (1,1,'Renault','Zoé','AB-123-CD',4,0),
  (2,1,'Peugeot','308','EF-456-GH',4,1),
  (3,2,'Toyota','Yaris','IJ-789-KL',4,1);

-- Instantané fictif au 9 mars 2026. La capacité publiée inclut les places déjà prises.
-- Le trajet 1 est complet : 2 confirmées + 1 en attente. Le trajet 3 n'a aucune réservation.
INSERT INTO trajet
  (id, conducteur_id, vehicule_id, ville_depart, ville_arrivee, date_trajet,
   heure_depart, places_disponibles, prix_par_place, statut) VALUES
  (1,1,1,'Nantes','Saint-Nazaire','2026-03-10','07:30',3,5.50,'complet'),
  (2,2,3,'Lyon','Villeurbanne','2026-03-11','08:00',3,2.50,'ouvert'),
  (3,1,2,'Nantes','Clisson','2026-03-13','08:00',3,3.50,'ouvert');

INSERT INTO reservation
  (id, passager_id, trajet_id, date_reservation, nb_places_reservees, statut) VALUES
  (1,3,1,'2026-03-08',2,'confirmée'),
  (2,4,1,'2026-03-09',1,'en attente'),
  (3,3,2,'2026-03-09',1,'confirmée'),
  (4,5,1,'2026-03-07',1,'annulée');

-- Les identifiants sont fournis explicitement. Aligner les séquences SERIAL.
ALTER SEQUENCE conducteur_id_seq RESTART WITH 4;
ALTER SEQUENCE passager_id_seq RESTART WITH 7;
ALTER SEQUENCE vehicule_id_seq RESTART WITH 4;
ALTER SEQUENCE trajet_id_seq RESTART WITH 4;
ALTER SEQUENCE reservation_id_seq RESTART WITH 5;

-- Facultatif pour satisfaire le minimum UML de 1 véhicule par conducteur.
-- INSERT INTO vehicule (conducteur_id, marque, modele, immatriculation, nb_places, critair)
-- VALUES (3,'Renault','Clio','MN-234-OP',4,1);

SELECT (SELECT COUNT(*) FROM conducteur) AS conducteurs,
       (SELECT COUNT(*) FROM passager) AS passagers,
       (SELECT COUNT(*) FROM vehicule) AS vehicules,
       (SELECT COUNT(*) FROM trajet) AS trajets,
       (SELECT COUNT(*) FROM reservation) AS reservations;
COMMIT;

-- B. Lecture dans le schéma public
-- 1. Attendu : trajet 3, Nantes vers Clisson le 13 mars à 08 h.
-- Le trajet 1 est complet. Le trajet 2 part de Lyon.
SELECT id, ville_depart, ville_arrivee, date_trajet, heure_depart,
       places_disponibles, prix_par_place
FROM public.trajet
WHERE ville_depart = 'Nantes' AND statut = 'ouvert'
ORDER BY date_trajet ASC, heure_depart ASC, id ASC;

-- 2. Une ligne par réservation confirmée. Attendu : Martin, Saïd, 2 places.
-- Le CHECK de la migration impose 'confirmée' avec accent.
SELECT p.nom, p.prenom, r.nb_places_reservees
FROM public.reservation AS r
INNER JOIN public.passager AS p ON p.id = r.passager_id
WHERE r.trajet_id = 1 AND r.statut = 'confirmée';

-- 3. Attendu : Dupont 2, Nguyen 1, Bernard 0.
-- COUNT(t.id) ignore le NULL du LEFT JOIN pour Jules, contrairement à COUNT(*).
SELECT c.nom, c.prenom, COUNT(t.id) AS nb_trajets
FROM public.conducteur AS c
LEFT JOIN public.trajet AS t ON t.conducteur_id = c.id
GROUP BY c.id, c.nom, c.prenom
ORDER BY nb_trajets DESC, c.id;

-- 4. PostgreSQL utilise NO ACTION par défaut. RESTRICT interdit immédiatement
-- la suppression d’une ligne encore référencée. NO ACTION peut être différé
-- si la contrainte est définie comme différable et le contrôle différé.
-- CASCADE supprime les lignes dépendantes sur les liens configurés ainsi.
-- Une cascade complète jusqu’aux réservations nécessiterait de modifier
-- les contraintes qui bloquent la suppression dans cette version.
-- SET NULL échouerait ici car les colonnes conducteur_id sont NOT NULL.
-- C. Suppression protégée. Exécuter tout ce bloc ensemble.
-- 4. CASCADE vers vehicule, RESTRICT depuis trajet. Attendu : SQLSTATE 23503.
-- Le gestionnaire d'exception annule l'essai même si la suppression réussit.
DO $$
DECLARE contrainte text;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.trajet WHERE conducteur_id = 1) THEN
    RAISE EXCEPTION 'Le conducteur 1 doit avoir au moins un trajet pour ce test.';
  END IF;
  BEGIN
    DELETE FROM public.conducteur WHERE id = 1;
    RAISE EXCEPTION 'Suppression acceptée contrairement au résultat attendu. Essai annulé.';
  EXCEPTION WHEN foreign_key_violation THEN
    GET STACKED DIAGNOSTICS contrainte = CONSTRAINT_NAME;
    RAISE NOTICE 'Refus attendu (23503), contrainte %', contrainte;
  END;
END $$;

-- Vérification après le refus : 1 conducteur, 2 véhicules, 2 trajets.
SELECT (SELECT COUNT(*) FROM public.conducteur WHERE id = 1) AS conducteur_conserve,
       (SELECT COUNT(*) FROM public.vehicule WHERE conducteur_id = 1) AS vehicules_conserves,
       (SELECT COUNT(*) FROM public.trajet WHERE conducteur_id = 1) AS trajets_conserves;
