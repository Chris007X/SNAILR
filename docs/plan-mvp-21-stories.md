# SnailR — Plan de mise en œuvre des 21 user stories

28 octobre 2026 · Christophe Poulain · Version 1, à relire en mode UX avant tout code

## Ce que je demande à la relecture UX

Ce document décrit ce que Claude Code va construire dans le repo SnailR, story par story, à partir du « Dossier UX complet et roadmap MVP » (version 4 du 28 octobre 2026). Il ne contient pas de code.

Merci de relire en priorité :

1. Les décisions de la partie 2, qui changent l'expérience de départ (mode sans compte).
2. Les écarts entre le dossier et ce qui sera livré, signalés « Écart » dans la partie 4.
3. Les questions ouvertes de la partie 6, qui bloquent certaines stories.

Pour chaque remarque, indiquer la story concernée (US01 à US21) et si elle change le lot 1, le seul indispensable pour le test de vendredi.

## 1. Point de départ

**Le repo existe déjà.** C'est une application Rails 8 (Hotwire, Stimulus, Postgres) issue d'un projet de groupe Le Wagon. Le dossier supposait à tort un prototype React. Décision prise : on reste sur Rails, et la partie 15 du dossier sera adaptée.

**Ce qui marche déjà** : saisie d'un objectif, découpage en 5 étapes par une IA (Gemini, en tâche de fond), spirale dessinée avec les 5 étapes, validation d'une étape avec barre de progression, sauvegarde en base, liste de plusieurs objectifs.

**Ce qui contredit le dossier aujourd'hui** :

- Il faut créer un compte (e-mail et mot de passe) avant de saisir un objectif.
- N'importe quelle étape se valide, dans n'importe quel ordre, depuis une fenêtre modale.
- La spirale met en avant la dernière étape, pas l'étape en cours, et elle est dessinée en canvas, pas en SVG.
- Affiner les étapes par le chat efface toutes les étapes, donc la progression revient à zéro.
- Des points (XP) choisis par l'IA sont visibles par tout le monde, version A comprise.
- Aucune mesure d'usage.
- Police externe (Google Fonts), icônes Font Awesome, image bitmap, pas de `lang="fr"`, pas de prise en compte du mouvement réduit.
- La page d'accueil promet « Suivi du temps » et « Statistiques », absents du produit.

## 2. Décisions qui changent l'expérience

| N° | Décision | Effet pour l'utilisateur | Justification dans le dossier |
| --- | --- | --- | --- |
| D1 | Mode sans compte : un identifiant anonyme créé à la première visite, stocké dans le navigateur et en base | On arrive sur la saisie, sans inscription. Les comptes existants continuent de fonctionner | Parcours de Nadia, étape 1 : « Pas de compte, un seul champ » |
| D2 | E-mail demandé seulement après la première étape validée, par lien magique sans mot de passe | Plus de mot de passe à créer | US09 |
| D3 | Une seule étape validable : l'étape en cours | On ne peut plus valider l'étape 4 avant l'étape 1 | US04, la spirale « regarde devant » |
| D4 | Une étape validée ne peut jamais être effacée ni dévalidée | Le chat « Affiner » disparaît, remplacé par « Trop gros » sur l'étape en cours | F05, « jamais de recul » |
| D5 | Les points ne s'affichent qu'en version B | En version A, aucune mention de points ni de badges | US12, US16 |
| D6 | Un seul appel à l'IA par objectif, avec un nouvel essai au plus | Le titre de l'objectif est demandé dans le même appel que les étapes | Partie 10.3, « un appel, un cache » |
| D7 | Le modèle d'IA reste Gemini pour vendredi, interchangeable en une ligne | Aucun | Le dossier dit Claude, à trancher selon le coût et la qualité |
| D8 | Fonctions retirées de l'écran : dictée vocale, export en .txt, vidéos YouTube, suppression d'objectif | Écrans plus simples | Elles ne sont dans aucune story. La dictée vocale pourrait être gardée, voir question Q4 |

## 3. Méthode de travail

- Une story à la fois, un commit par story, message qui commence par son numéro.
- Après chaque story : comment vérifier ses critères d'acceptation dans le navigateur.
- Les dix critères d'accessibilité (A01 à A10) appliqués dès la première story.
- UX writing du dossier : « Découper », « C'est fait », « Trop gros », « Pas aujourd'hui », « Voir tout le chemin », « Me relancer ». Majuscule au début, pas de point final sur les boutons, jamais « Valider » ni « OK », aucun point d'exclamation.
- Cinq lots. On coupe par la fin, jamais au milieu. Si tout n'est pas vérifié jeudi soir, le test de vendredi se fait avec les lots vérifiés.

## 4. Les cinq lots, story par story

### Lot 1 — MVP du test de vendredi (indispensable)

| Story | Ce qui sera construit | Écart avec le dossier |
| --- | --- | --- |
| US01 Saisir l'objectif | Écran de saisie accessible sans compte. Un champ avec un libellé visible, 200 caractères maximum, compteur « 0 sur 200 », bouton pleine largeur « Découper ». Message d'erreur sous le champ s'il est vide. Phrase d'accroche « Un objectif trop gros ? On commence petit. » et mention « Pas de compte, pas d'inscription » | Aucun |
| US02 Découper en 5 étapes | Nouveau prompt de la partie 15.4 : 5 étapes, étape 1 de 30 minutes au plus, un verbe à l'infinitif, une seule action, une durée par étape. Contrôle côté serveur, un second essai automatique, puis le message « Je n'ai pas réussi à découper cet objectif. Essayez de le formuler autrement. » Attente affichée : « Je cherche votre première étape » | Écart : l'attente reste un indicateur animé simple. La « spirale qui se dessine pendant l'appel » est en bonus |
| US03 Spirale | **Arbitrage du 28 octobre, après essai** : la version en carrés de Fibonacci a été construite puis annulée, Christophe préfère la spirale existante (courbe logarithmique, un point par étape, une fenêtre au clic). Elle est conservée. Reste à faire dessus : mettre en avant l'étape en cours (point plus grand), lisibilité des intitulés, accessibilité des points au clavier, liste masquée pour les lecteurs d'écran | Écart accepté : pas de carrés, l'étape en cours n'occupe pas 40 % de la largeur |
| US04 Valider une étape | Bouton « C'est fait » pleine largeur sous la spirale, plus de fenêtre modale. Jauge avec texte « 1 sur 5 », remplie en 600 ms, puis zoom de 800 ms vers l'étape suivante, qui devient la plus grande. Mouvement réduit respecté (changement instantané). Message de clôture sous la spirale : « Rien d'autre à faire aujourd'hui. » | Aucun |
| US05 Retrouver sa progression | Sauvegarde en base liée à l'identifiant anonyme. Rouvrir l'app restitue l'état exact. Date de validation enregistrée, jamais remise à vide | Écart : sauvegarde en base dès vendredi, pas en stockage local. Le repo a déjà une base, c'est plus simple que le repli du dossier |
| US06 Mesure | Table d'événements. Événements du cœur : session_ouverte, objectif_cree, decoupage_recu, etape_validee, session_fermee, avec horodatage, identifiant anonyme et variante. Les trois requêtes SQL de la partie 15.5, documentées dans le repo | Aucun |
| US12 Interrupteur A/B | Variante A ou B enregistrée par utilisateur. Bascule manuelle par `?version=B` dans l'adresse ou par un bouton dans Compte. Rien de la version B n'est affiché en A. Variante enregistrée dans session_ouverte | Le partage automatique pair ou impair reste pour novembre, comme prévu |
| US16 Points et badges (version B) | Points attribués seulement à « C'est fait » : 10 pour l'étape 1, jusqu'à 50 pour l'étape 5, doublés sur l'objectif principal. Total sous la spirale, jamais en baisse. Score en paliers nommés (« Palier 1 : premier pas » à « Palier 5 : arrivé »), nombre exact au toucher, une seule teinte chaude, jamais de rouge, texte équivalent. Badges en texte à 1, 3 et 5 étapes validées. Événement points_gagnes | Aucun. Les points proposés aujourd'hui par l'IA sont supprimés |

### Lot 2 — La spirale enrichie

| Story | Ce qui sera construit | Écart |
| --- | --- | --- |
| US08 Voir tout le chemin | Bouton « Voir tout le chemin » et pincement qui dézoome. Bulle « Pincez pour voir tout le chemin » affichée une seule fois, fermable au clavier | Aucun |
| US10 Trop gros | Bouton secondaire « Trop gros » sous « C'est fait », sur l'étape en cours. Nouvel appel avec une contrainte de 15 minutes. L'ancienne étape devient la suivante | Le dossier limite « Trop gros » à l'étape 1. Proposition : l'autoriser sur toute étape en cours, voir Q2 |
| US18 Pas aujourd'hui | Bouton secondaire « Pas aujourd'hui » à côté de « Trop gros ». Trois choix : demain soir, samedi matin, je choisis. Aucun compteur, aucun message de retard | Aucun |
| US20 Types d'étapes | Le prompt renvoie un type par étape (action, défi, lecture, quiz, preuve, pause), jamais deux fois le même de suite, étape 1 en action ou quiz. Type affiché en petit sur le carré | Aucun |

### Lot 3 — Les objectifs

| Story | Ce qui sera construit | Écart |
| --- | --- | --- |
| US13 Plusieurs objectifs | Bouton « Nouvel objectif », un objectif principal (un seul), changement de principal en un geste, limite de 5 objectifs ouverts. La spirale s'ouvre sur le principal | Aucun |
| US14 Mes objectifs | Écran « Mes objectifs » : intitulé, « 2 sur 5 » en texte et en jauge, date de la dernière étape faite, principal en premier. Aucun pourcentage, aucun classement | Écart : le pourcentage actuel disparaît |
| US21 Où et quand | Après le message de clôture, deux champs facultatifs (lieu, moment) et un bouton « Plus tard ». Le moment devient le créneau de relance | Aucun |
| US11 Sous-étapes | Une étape peut être redécoupée en sous-spirale, avec retour à la spirale parente. Profondeur limitée à 2 | Aucun |
| Menu | Un seul niveau de menu, quatre entrées : Mes objectifs, Chemin parcouru, Relance, Compte. Retour vers la spirale depuis chaque écran | Le dossier se contredit : trois entrées en partie 11, quatre en partie 8. Je suis la partie 8 |

### Lot 4 — Relances et compte

| Story | Ce qui sera construit | Écart |
| --- | --- | --- |
| US07 Relance | Choix d'un jour et d'une heure. E-mail en texte brut au créneau choisi, avec la prochaine étape et sa durée. Désinscription en un clic. Une relance par semaine au plus, jamais deux sur la même étape sans action entre les deux | Les envois réels attendent une clé Resend et un domaine. Notification PWA en bonus |
| US19 Relance avec réparation | Un seul modèle de texte : l'acte (« Ton étape 2 attend »), la durée (« 15 minutes »), la réparation (« On la coupe en deux ? »). Après 10 jours sans session, mode reprise : une étape de 5 minutes, sans mention de l'absence | Le dossier mélange « tu » et « vous ». Voir Q3 |
| US09 E-mail et lien magique | Invitation à laisser son e-mail après la première étape validée, jamais avant. Lien magique sans mot de passe pour retrouver son chemin sur un autre appareil | Même dépendance à l'envoi d'e-mails |
| PWA | Manifeste et service worker activés, l'app s'installe depuis le navigateur | Aucun |

### Lot 5 — Explorer et offres

| Story | Ce qui sera construit | Écart |
| --- | --- | --- |
| US15 Explorer | Écran « Explorer » : 6 à 8 catégories, recherche avec autocomplétion, objectifs recommandés par l'app. Choisir un objectif lance le découpage normal. Case « partager mon objectif, anonymement », jamais pour un mineur | La liste d'objectifs recommandés est à rédiger. Je propose un premier jet, à valider |
| US17 Offres partenaires | Mécanisme seulement : table d'offres vide, déblocage par seuil de points, accord explicite pour recevoir des offres, mineurs exclus | Aucune offre réelle, et aucune offre inventée. Le dossier place cette story après décembre |

## 5. Ce qui s'applique à tous les lots

- **Accessibilité** : parcours complet au clavier, contraste 4,5:1 pour le texte, texte de 16 px minimum, zones tactiles de 44 px, progression jamais donnée par la couleur seule, `lang="fr"`, un seul h1 par écran.
- **Écoconception** : police système, icônes en SVG inline, suppression de Google Fonts, de Font Awesome et du JavaScript de Bootstrap, aucune image bitmap. Session sous 300 Ko.
- **Mineurs** : case « J'ai moins de 18 ans » dans Compte, qui force la version A et désactive tout partage.
- **Page d'accueil** : promesses alignées sur le produit réel, plus de « Suivi du temps » ni de « Statistiques ».

## 6. Questions ouvertes pour la relecture UX

| N° | Question | Story | Ma proposition |
| --- | --- | --- | --- |
| Q1 | Que voit un utilisateur qui revient avec un objectif déjà commencé : la saisie ou la spirale ? | US05 | La spirale de l'objectif principal, comme le dit la partie 8 |
| Q2 | « Trop gros » seulement sur l'étape 1, ou sur toute étape en cours ? | US10 | Toute étape en cours |
| Q3 | Tutoiement ou vouvoiement ? Le dossier utilise les deux (« Votre première étape », « Ton étape 2 attend ») | Toutes | Vouvoiement à l'écran, à confirmer pour les relances |
| Q4 | Garder la dictée vocale sur la saisie ? Elle aide Bernard, mais elle n'est dans aucune story | US01 | La garder, en bouton secondaire accessible |
| Q5 | L'objectif reçoit-il un titre court généré par l'IA, ou garde-t-on la phrase saisie ? | US02, US14 | Garder la phrase saisie, tronquée à l'affichage. Cela évite un appel |
| Q6 | La mascotte (escargot) et le nom « Snail-R » restent-ils, alors que le dossier reporte le nom et le logo après décembre ? | Toutes | Garder « SnailR » en petit, retirer l'emoji |
| Q7 | Où placer le total de points en version B : sous la spirale, ou dans l'en-tête ? | US16 | Sous la spirale, comme le dit US16 |

## 6 bis. Arbitrages rendus le 28 octobre 2026 (plan validé)

| Question | Décision |
| --- | --- |
| Q1 | Au retour, la spirale de l'objectif principal. Si ses cinq étapes sont faites, l'écran de saisie avec la ligne « Objectif terminé. Un autre ? » |
| Q2 | « Trop gros » sur toute étape en cours |
| Q3 | Vouvoiement partout, écrans et relances |
| Q4 | Dictée vocale conservée, bouton secondaire accessible au clavier avec libellé visible |
| Q5 | La phrase saisie sert de titre, tronquée à l'affichage. Aucun titre généré : D6 est corrigée, le prompt ne demande que les étapes |
| Q6 | « SnailR » en texte, sans emoji ni mascotte |
| Q7 | Total de points en B sous la spirale, à côté de la jauge |

Consignes ajoutées : l'identifiant anonyme ne figure jamais dans l'adresse (cookie et base) ; focus visible au clavier (A01) et mouvement réduit (A08) dans la liste commune ; une relance par semaine au plus par défaut. Lot 1 : la PWA minimale passe en bonus. Lot 5 : six catégories et trois objectifs recommandés par catégorie au premier jet, relus et réécrits par Christophe avant mise en ligne.

**Arbitrage du 29 octobre** : la case du Compte certifie « J'ai 18 ans ou plus », comme sur la plupart des sites. Sans elle, la personne est traitée comme mineure (version A, pas de partage, pas d'offres). Conséquences gardées : `?version=B` ne suffit plus, le testeur doit cocher la case (scénario 6 de vendredi) ; en novembre, la répartition A/B ne met en B que les personnes qui l'ont cochée.

## 7. Ce qui dépend de Christophe

- Valider ce plan, puis chaque lot avant le suivant.
- La clé Gemini (le fichier `.env` existe, la clé reste à vérifier) ou une clé Claude si on change de modèle.
- Un compte Resend et un domaine pour les e-mails (lot 4).
- Le déploiement (Heroku ou Render) et le test sur deux téléphones, Android et iPhone.
- La liste des objectifs recommandés (lot 5).
- Rappel : ce code a été écrit à 90 % par trois co-auteurs du bootcamp. Un accord écrit avec eux est à prévoir avant toute exploitation commerciale.

## Ajout du 29 octobre : marques partenaires exemple et page Points

- `config/marques_partenaires.yml` : une marque fictive par catégorie, avec une promotion (« -30 % ») ou un cadeau, et les points requis (60 ou 120, calés sur les paliers de `Scoring`). À remplacer par les partenaires signés ; le catalogue `Offre` (US17) reste la source des offres sous la spirale.
- Autocomplétion : chaque objectif recommandé porte l'icône boutique ou cadeau et sa bulle, qui mène à `/partenaires/:slug`. Jamais pour une personne mineure (règle de l'US17), donc rien tant que la case « J'ai 18 ans ou plus » n'est pas cochée dans Compte.
- `/points` : le barème (10 à 50 points selon l'étape, doublés en principal, moitié pour une sous-étape), la preuve demandée à partir de l'étape 3 (`Scoring::PROOF_FROM_POSITION`), les étapes de la personne avec leurs points, et ce que les points débloquent.
- La preuve est affichée dans le barème mais pas encore exigée au moment de valider une étape : à décider.

## Ajout du 29 octobre : barre d'onglets en pied

- Cinq onglets, mobile d'abord : Objectifs, Réalisations, « + » Nouvel objectif au centre, Partenaires, Compte. Le menu du haut disparaît, le 🌀 reste le retour à l'accueil.
- Réalisations réunit l'ancienne page Points : total, palier, points gagnés par étape faite, barème (`/points` redirige vers `/realisations#bareme`).
- Relance vit dans Compte (`/relance` redirige vers `/compte#relance`), les liens des e-mails ne changent pas.
- Partenaires (`/partenaires`) liste les marques exemple, leurs offres et les points requis, jamais pour une personne mineure.
- Barre de chargement Turbo masquée, pas de surbrillance au toucher ; la liste de suggestions de l'accueil a un bouton Fermer.
- Réalisations a deux volets : « Moi » (progression, points, barème) et « Palmarès » (les objectifs les plus terminés, en nombres, jamais les personnes ; `Objective.palmares`). Un classement de personnes resterait à décider : pseudo, accord explicite, jamais pour un mineur.
- UI néomorphique (29 octobre, d'après la planche jointe) : nacre froide `#EDEFF5`, lumière en haut à gauche, ombre en bas à droite, champs et jauge en creux, barre d'onglets en pastille arrondie flottante, onglet actif en pastille indigo avec libellé.
- Sur un écran de 760 px ou plus, l'app se présente dans le cadre d'un smartphone (390 × 844, encoche, barre d'accueil), comme un prototype : `.device` et `.device-screen` dans le layout. Sur un téléphone, pas de cadre.

## Ajout du 29 octobre : Explorer enrichi

- L'intro disparaît. En tête : « Les défis à la une » (`Objective.tendances`, les intitulés les plus choisis sur 14 jours, avec les 150 points d'un défi) et « Ce qui rapporte le plus » (défi, défi principal, étape 5, et mes propres étapes les mieux payées ; jamais celles des autres, une étape est privée).
- Catalogue : douze objectifs par catégorie dans `config/objectifs_recommandes.yml`, à relire par Christophe. Les puces de catégories ont quitté le haut d'Explorer, les volets suffisent.
- « Soumettre un défi », dans l'onglet Mes défis : une personne majeure propose un défi ou une étape (`Proposition`), tout le monde vote (une voix par personne, `PropositionVote`), le compte est visible ; à `Proposition::SEUIL` (10) votes la proposition entre dans sa catégorie d'Explorer, avec la source `communaute`.
- Un intitulé de tendance n'est montré que s'il vient du catalogue ou d'un objectif partagé par une personne majeure.

## Ajout du 29 octobre, soir : l'entrée, le minuteur, l'après-étape

- **L'entrée** (`/bienvenue`, `BienvenueController`) : deux écrans avant la première saisie, la promesse puis une seule question, l'âge. La réponse règle `majeur` et `onboarded_at`. On la saute si la personne arrive par un lien partagé (`?objectif=`) ou a déjà un défi.
- **Plus d'interrupteur A/B visible.** `variante` vaut B par défaut (migration), la version A reste servie aux personnes mineures par `User#variant` ; `?version=A` reste pour les essais. Compte ne règle plus que l'âge et l'accord pour les offres.
- **« Je commence »** dans la fenêtre de l'étape quand elle a une durée : minuteur sur la durée, gardé en mémoire locale, « C'est fait » n'apparaît qu'après ; « C'est déjà fait » pour ce qui a été fait ailleurs ; événement `etape_commencee`. Jamais de reproche quand le temps est passé.
- **L'après-étape séquencé** : la carte de clôture seule, avec la coche et les points gagnés, puis « Où et quand », puis la bulle « Voir tout le chemin ». L'invitation à laisser son e-mail attend la visite suivante (dix minutes au moins après la dernière étape faite).
- **« Proposer dans Explorer » retiré** de Mes défis, avec le volet « Partagés par d'autres personnes » ; la route `toggle_share` et la colonne `partage` restent, les tendances n'affichent un intitulé hors catalogue que s'il a été partagé par un adulte.
- **Explorer** : « Ce qui rapporte le plus » ne montre que les étapes de la personne elle-même.

## Ajout du 29 octobre, soir : la latence

- **Catalogue pré-découpé** : `config/catalogue_decoupe.yml`, produit par `bin/rails catalogue:predecouper` (une fois, 72 appels à l'IA, relisible dans le dépôt). Un défi du catalogue choisi dans l'accueil ou Explorer ouvre sa spirale tout de suite, sans tâche de fond ; l'événement `decoupage_recu` porte `source: catalogue` et `delai_ms: 0`. À relancer quand le catalogue change (`FORCE=1` pour tout refaire).
- **Défis libres** : la réponse de l'IA est lue en flux ; dès que l'intitulé de l'étape 1 est complet, il s'affiche sous la spirale d'attente (« Première étape : … Je prépare les suivantes »), le reste arrive derrière. `ObjectiveSplitter#on_first_step`, diffusé par Turbo depuis `LlmResponseJob`.
- **Sans phase de réflexion** : `ObjectiveSplitter.chat_rapide` appelle le modèle avec `with_thinking(budget: 0)` pour tous les appels de l'app. Mesuré le 29 octobre sur un défi libre : étape 1 à 1,3 s, réponse complète à 1,9 s, contre 13,6 s et 14,2 s avec réflexion ; réponse valide dans les deux cas.
- Les tests tournent sans le catalogue pré-découpé (`CatalogueDecoupe.desactiver!`), sauf celui qui vérifie que les 72 défis sont couverts et valides.


## Décision du 29 octobre, soir : le modèle « défis soutenus » seul

Arbitrage de Christophe après l'audit UX et la comparaison des modèles : pas de monnaie de points affichée, des marques qui soutiennent des défis précis.

- **Les points restent une mesure interne** (`Scoring`, `users.total_xp`, `steps.xp_reward`) : ils nomment les paliers et serviront à rendre des comptes aux marques. Ils ne s'affichent plus nulle part : plus de badges « 150 pts », plus de barème, plus de « +20 points » sur la carte de fête, plus de chiffre à côté du palier.
- **Une marque soutient des défis** (`config/marques_partenaires.yml`, clé `defis`) : deux défis du catalogue par marque, douze sur 72, une minorité choisie. Son cadeau ou sa promotion se débloque quand la personne termine l'un d'eux (`MarquePartenaire#debloquee_par?`, événement `cadeau_debloque`). Pas de bonus de points, pas de seuil.
- **Où ça se voit** : badge « Soutenu par » avec le mini logo sur les défis soutenus (suggestions de l'accueil, Explorer), volet « Les défis soutenus » dans Explorer, ligne « Soutenu par Foulée · un cadeau à la fin » sous le titre de la spirale, carte de fête « Plus que 2 étapes avant le cadeau Foulée » puis « Cadeau débloqué », onglet Partenaires renommé « Défis soutenus » avec l'état de chaque défi (Je me lance, Reprendre, Terminé), page de marque idem.
- **Réalisations** : le palier nommé (version avec points, majeurs), les étapes faites, les défis terminés ; plus de total ni de barème.
- **Règles tenues** : jamais pour une personne mineure, défis soutenus minoritaires et toujours signalés, la motivation première reste le défi. Le catalogue `Offre` (US17) reste dormant, à fusionner quand un partenaire signe.
