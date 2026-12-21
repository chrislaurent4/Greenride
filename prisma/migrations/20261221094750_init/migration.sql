-- CreateTable
CREATE TABLE "conducteur" (
    "id" SERIAL NOT NULL,
    "nom" VARCHAR(100) NOT NULL,
    "prenom" VARCHAR(100) NOT NULL,
    "email" VARCHAR(255) NOT NULL,
    "telephone" VARCHAR(25),
    "date_inscription" DATE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "note_moyenne" DOUBLE PRECISION NOT NULL DEFAULT 0,

    CONSTRAINT "conducteur_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "passager" (
    "id" SERIAL NOT NULL,
    "nom" VARCHAR(100) NOT NULL,
    "prenom" VARCHAR(100) NOT NULL,
    "email" VARCHAR(255) NOT NULL,
    "telephone" VARCHAR(25),
    "date_inscription" DATE NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "passager_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "vehicule" (
    "id" SERIAL NOT NULL,
    "conducteur_id" INTEGER NOT NULL,
    "marque" VARCHAR(80) NOT NULL,
    "modele" VARCHAR(80) NOT NULL,
    "immatriculation" VARCHAR(20) NOT NULL,
    "nb_places" SMALLINT NOT NULL,
    "critair" SMALLINT NOT NULL,

    CONSTRAINT "vehicule_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "trajet" (
    "id" SERIAL NOT NULL,
    "conducteur_id" INTEGER NOT NULL,
    "vehicule_id" INTEGER NOT NULL,
    "ville_depart" VARCHAR(120) NOT NULL,
    "ville_arrivee" VARCHAR(120) NOT NULL,
    "date_trajet" DATE NOT NULL,
    "heure_depart" TIME(0) NOT NULL,
    "places_disponibles" SMALLINT NOT NULL,
    "prix_par_place" DOUBLE PRECISION NOT NULL,
    "statut" TEXT NOT NULL DEFAULT 'ouvert',

    CONSTRAINT "trajet_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "reservation" (
    "id" SERIAL NOT NULL,
    "passager_id" INTEGER NOT NULL,
    "trajet_id" INTEGER NOT NULL,
    "date_reservation" DATE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "nb_places_reservees" SMALLINT NOT NULL,
    "statut" TEXT NOT NULL DEFAULT 'en attente',

    CONSTRAINT "reservation_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "conducteur_email_key" ON "conducteur"("email");

-- CreateIndex
CREATE UNIQUE INDEX "passager_email_key" ON "passager"("email");

-- CreateIndex
CREATE UNIQUE INDEX "vehicule_immatriculation_key" ON "vehicule"("immatriculation");

-- CreateIndex
CREATE UNIQUE INDEX "vehicule_id_conducteur_id_key" ON "vehicule"("id", "conducteur_id");

-- CreateIndex
CREATE INDEX "reservation_trajet_id_idx" ON "reservation"("trajet_id");

-- AddForeignKey
ALTER TABLE "vehicule" ADD CONSTRAINT "vehicule_conducteur_id_fkey" FOREIGN KEY ("conducteur_id") REFERENCES "conducteur"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "trajet" ADD CONSTRAINT "trajet_conducteur_id_fkey" FOREIGN KEY ("conducteur_id") REFERENCES "conducteur"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "trajet" ADD CONSTRAINT "trajet_vehicule_id_conducteur_id_fkey" FOREIGN KEY ("vehicule_id", "conducteur_id") REFERENCES "vehicule"("id", "conducteur_id") ON DELETE RESTRICT ON UPDATE RESTRICT;

-- AddForeignKey
ALTER TABLE "reservation" ADD CONSTRAINT "reservation_passager_id_fkey" FOREIGN KEY ("passager_id") REFERENCES "passager"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "reservation" ADD CONSTRAINT "reservation_trajet_id_fkey" FOREIGN KEY ("trajet_id") REFERENCES "trajet"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- Règles supplémentaires de GreenRide
COMMENT ON COLUMN conducteur.note_moyenne IS 'Moyenne des avis stockée pour accélérer les lectures. Recalcul après modification des avis. 0 sans avis.';
ALTER TABLE conducteur ADD CONSTRAINT conducteur_note_check CHECK (note_moyenne BETWEEN 0 AND 5);
ALTER TABLE vehicule ADD CONSTRAINT vehicule_places_check CHECK (nb_places > 0),
 ADD CONSTRAINT vehicule_critair_check CHECK (critair BETWEEN 0 AND 5);
ALTER TABLE trajet ADD CONSTRAINT trajet_places_check CHECK (places_disponibles > 0),
 ADD CONSTRAINT trajet_prix_check CHECK (prix_par_place >= 0);
ALTER TABLE reservation ADD CONSTRAINT reservation_places_check CHECK (nb_places_reservees > 0);

-- Capacité publiée. Les demandes en attente bloquent une place.
-- Sérialiser les écritures concurrentes sur le même trajet en READ COMMITTED.
CREATE FUNCTION verifier_places() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE capacite integer; occupees bigint;
BEGIN
  IF TG_TABLE_NAME = 'reservation' THEN
    IF NEW.statut = 'annulée' THEN RETURN NEW; END IF;
    SELECT places_disponibles INTO capacite FROM trajet
      WHERE id = NEW.trajet_id FOR UPDATE;
    SELECT COALESCE(SUM(nb_places_reservees),0) INTO occupees FROM reservation
      WHERE trajet_id = NEW.trajet_id AND statut <> 'annulée'
      AND id <> NEW.id;
    occupees := occupees + NEW.nb_places_reservees;
  ELSIF TG_TABLE_NAME = 'trajet' THEN
    SELECT nb_places INTO capacite FROM vehicule WHERE id = NEW.vehicule_id FOR UPDATE;
    IF NEW.places_disponibles > capacite THEN RAISE EXCEPTION 'Capacité du véhicule dépassée'; END IF;
    capacite := NEW.places_disponibles;
    SELECT COALESCE(SUM(nb_places_reservees),0) INTO occupees FROM reservation
      WHERE trajet_id = NEW.id AND statut <> 'annulée';
  ELSE
    IF EXISTS (SELECT FROM trajet WHERE vehicule_id = NEW.id AND places_disponibles > NEW.nb_places)
      THEN RAISE EXCEPTION 'Capacité insuffisante pour un trajet existant'; END IF;
    RETURN NEW;
  END IF;
  IF occupees > capacite THEN RAISE EXCEPTION 'Capacité du trajet dépassée'; END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER reservation_places BEFORE INSERT OR UPDATE ON reservation FOR EACH ROW EXECUTE FUNCTION verifier_places();
CREATE TRIGGER trajet_places BEFORE INSERT OR UPDATE OF places_disponibles, vehicule_id ON trajet FOR EACH ROW EXECUTE FUNCTION verifier_places();
CREATE TRIGGER vehicule_places BEFORE UPDATE OF nb_places ON vehicule FOR EACH ROW EXECUTE FUNCTION verifier_places();

ALTER TABLE trajet ADD CONSTRAINT trajet_statut_check CHECK (statut IN ('ouvert','complet','annulé','terminé'));
ALTER TABLE reservation ADD CONSTRAINT reservation_statut_check CHECK (statut IN ('confirmée','annulée','en attente'));
