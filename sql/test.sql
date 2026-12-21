-- Test transactionnel sur une base de TP vide.
BEGIN;
INSERT INTO conducteur(id,nom,prenom,email,telephone) VALUES
(-1,'Test','A','a@example.org','0100000000'),(-2,'Test','B','b@example.org','0200000000');
INSERT INTO vehicule(id,conducteur_id,marque,modele,immatriculation,nb_places,critair)
VALUES (-1,-1,'Test','Auto','TEST-01',4,1),(-2,-2,'Test','Auto','TEST-02',4,1);
INSERT INTO passager(id,nom,prenom,email,telephone) VALUES (-3,'Test','C','c@example.org','0300000000');
INSERT INTO trajet(id,conducteur_id,vehicule_id,ville_depart,ville_arrivee,date_trajet,heure_depart,places_disponibles,prix_par_place)
VALUES (-1,-1,-1,'Nantes','Saint-Nazaire',CURRENT_DATE,'07:30',3,4.50);
DO $$
BEGIN
  BEGIN
    UPDATE trajet SET vehicule_id=-2 WHERE id=-1;
    RAISE EXCEPTION 'Conducteur incompatible accepté';
  EXCEPTION WHEN foreign_key_violation THEN NULL;
  END;
END $$;
INSERT INTO reservation(id,passager_id,trajet_id,nb_places_reservees,statut)
VALUES (-1,-3,-1,2,'confirmée'),(-2,-3,-1,1,'en attente'),(-3,-3,-1,1,'annulée');
DO $$
BEGIN
  BEGIN
    UPDATE reservation SET statut='confirmée' WHERE id=-3;
    RAISE EXCEPTION 'Dépassement accepté';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM <> 'Capacité du trajet dépassée' THEN RAISE; END IF;
  END;
END $$;
ROLLBACK;
