# GreenRide

Base de données relationnelle pour une plateforme de covoiturage domicile-travail. Projet pédagogique réalisé dans le cadre de la formation Développeur web et web mobile de Studi.

**PostgreSQL 17 · Prisma ORM 7.10 · Docker Compose · SQL**

## Modèle métier

Un conducteur publie un trajet avec un véhicule qui lui appartient. Une personne peut aussi réserver des places sur le trajet d’un autre conducteur grâce à un profil passager distinct.

```mermaid
classDiagram
  direction TB
  Conducteur "1" *-- "1..*" Vehicule : possède
  Conducteur "1" -- "0..*" Trajet : propose
  Vehicule "1" -- "0..*" Trajet : assure
  Trajet "1" -- "0..*" Reservation : regroupe
  Passager "1" -- "0..*" Reservation : effectue
```

[Conception initiale et dictionnaire (PDF)](docs/conception.pdf) · [Classes UML](docs/greenride.mmd) · [Schéma Prisma](prisma/schema.prisma) · [Migration SQL](prisma/migrations/20261221094750_init/migration.sql)

Le schéma final suit les conventions du corrigé. Les tables sont au singulier, le téléphone est facultatif et la note moyenne stockée vaut zéro sans avis. Le tarif utilise Float pour cet exercice. Un montant en centimes ou un type décimal serait préférable pour la facturation. Une clé étrangère composée contrôle le couple véhicule et conducteur enregistré dans chaque trajet.

## Essayer en local

Avec Node.js 24, npm et Docker Compose, ouvrir un terminal à la racine du dépôt. Sur macOS ou Linux, créer le fichier local une seule fois.

```sh
cp -n .env.example .env
```

Dans `.env`, remplacer les deux occurrences de `REMPLACER` par le même mot de passe local alphanumérique. Garder ce fichier hors de Git.

```sh
npm ci
docker compose up -d --wait
npx prisma validate
npx prisma migrate dev
npx prisma generate
npm test
npm run seed
npx prisma studio
```

La migration initiale comprend les contrôles de capacité. Le test vérifie le refus d’un véhicule incompatible et d’une réservation en surnombre puis annule ses insertions. Le chargement des 17 lignes fictives exige une base vide et ne supprime aucune donnée existante. Pour arrêter le service, quitter Studio avec Ctrl+C puis exécuter `docker compose stop`.

## Explorer les données

Dans DBeaver, utiliser PostgreSQL sur `127.0.0.1`, port `5434`, base et utilisateur `greenride`. Exécuter uniquement les sections B et C du [script SQL](sql/greenride.sql) après le chargement pour afficher les résultats.

| Question | Résultat attendu |
|---|---|
| Quel trajet ouvert part de Nantes ? | Nantes → Clisson le 13 mars 2026 |
| Qui a confirmé sa réservation sur le trajet 1 ? | Saïd Martin, 2 places |
| Combien de trajets par conducteur ? | Camille 2, Linh 1, Jules 0 |
| Peut-on supprimer Camille ? | Refus de la clé étrangère, code 23503 |

Les demandes en attente bloquent les places. Les annulations les libèrent. Le jeu du corrigé laisse Jules sans véhicule, une exception documentée à la multiplicité minimale du modèle initial. Une insertion facultative dans le script permet de lui en attribuer un. Le maintien de cette règle, la vérification d’identité entre profils, le recalcul des notes et la synchronisation du statut restent à la charge de l’application.
