# Mesure : événements et indicateurs (US06)

Aucun outil tiers. Une table `events` dans Postgres, trois requêtes SQL, une tâche Rails. Conforme au RGPD sans bandeau : l'identifiant est anonyme, aucun contenu personnel n'est enregistré.

## Lancer les trois indicateurs

```bash
bin/rails indicateurs
```

Les requêtes sont dans `app/models/indicators.rb`.

## La table `events`

| Colonne | Contenu |
| --- | --- |
| `user_id` | Le visiteur (anonyme ou compte) |
| `name` | Le nom de l'événement, parmi la liste du plan de marquage (`Event::NAMES`) |
| `properties` | Les propriétés en JSON |
| `created_at` | Horodatage en UTC |

## Les cinq événements du cœur, enregistrés depuis vendredi

| Événement | Quand | Propriétés | Où dans le code |
| --- | --- | --- | --- |
| `session_ouverte` | Première requête, ou première requête après 30 minutes sans activité | `session_id`, `variante` (A ou B) | `ApplicationController#track_session` |
| `objectif_cree` | Clic sur « Découper » | `objectif_id`, `longueur` du texte | `ObjectivesController#create` |
| `decoupage_recu` | Réponse de l'IA reçue | `objectif_id`, `delai_ms`, `essais`, `succes`, `duree_etape1_min` | `LlmResponseJob` |
| `etape_affichee` | Une étape devient l'étape en cours (découpage reçu, validation de la précédente, « Trop gros ») | `objectif_id`, `numero`, `type` | `Event.track_step_shown` |
| `etape_validee` | Clic sur « C'est fait » | `objectif_id`, `numero`, `type`, `delai_s` depuis `etape_affichee` | `StepsController#mark_step_as_done` |
| `trop_gros` | Clic sur « Trop gros » | `objectif_id`, `numero` | `StepsController#shrink` |
| `vue_ensemble` | Ouverture de « Tout le chemin » | `declencheur` : bouton ou pincement | `spiral_controller.js` puis `EventsController` |
| `pas_aujourdhui` | Clic sur « Pas aujourd'hui » | `objectif_id`, `numero`, `creneau`, `date` | `StepsController#postpone` |
| `points_gagnes` | Après `etape_validee`, version B seulement | `points`, `total`, `objectif_id`, `objectif_principal` | `Scoring.award!` |
| `intention_saisie` | Lieu ou moment saisi après une validation | `objectif_id`, `numero`, `lieu_rempli`, `moment_rempli` | `StepsController#intention` |
| `objectif_principal_change` | « Rendre principal » | `objectif_id`, `objectifs_ouverts` | `ObjectivesController#make_principal` |
| `objectif_recommande_choisi` | Objectif pris dans la liste de l'accueil (US22) | `objectif_id`, `categorie`, `source` | `ObjectivesController#create` |
| `ordre_modifie` | « Monter » ou « Descendre » (US23) | `objectif_id`, `numero`, `sens` | `OrdersController#update` |
| `reponse_envoyee`, `reponse_aidee`, `reponse_acceptee` | « Envoyer ma réponse » (US24), puis l'aide ou l'acceptation | `objectif_id`, `numero`, `champs` ou `essais` | `StepsController#answer` |
| `relance_choisie`, `relance_envoyee`, `reparation_proposee`, `email_laisse` | Relance (US07, US19) et e-mail laissé (US09) | voir `RelanceScheduler` et `RelancesController` | — |
| `session_fermee` | L'onglet passe en arrière-plan ou se ferme | `session_id`, `duree_s` | `session_controller.js` (navigateur) puis `EventsController` |

`session_fermee` est envoyé par le navigateur à chaque passage en arrière-plan. Le serveur garde une seule ligne par session, avec la dernière durée connue.

Les autres événements du plan de marquage (`trop_gros`, `vue_ensemble`, `relance_choisie`, `points_gagnes`…) ont leur nom réservé dans `Event::NAMES` et seront émis par les stories suivantes.

## Les trois indicateurs

| Indicateur | Définition | Cible de décembre |
| --- | --- | --- |
| Retour à 7 jours | Part des visiteurs avec une `session_ouverte` entre J+5 et J+9 après leur première session, parmi ceux dont la première session date d'au moins 9 jours | 40 % |
| Taux d'étapes terminées | Part des étapes validées parmi celles devenues « en cours » depuis au moins 7 jours. Une étape est en cours depuis la création de l'objectif (étape 1) ou la validation de la précédente | 50 % |
| Durée médiane de session | Médiane de `duree_s` sur les `session_fermee` de plus de 5 secondes | Mesurée, sans cible |
| Étapes terminées avec et sans intention (US21) | Même règle que le taux d'étapes terminées, séparée selon qu'une intention (lieu ou moment) a été saisie pour l'étape | Comparaison, sans cible |

## Consulter les événements à la main

```bash
bin/rails runner 'Event.order(:created_at).last(20).each { |e| puts [e.created_at.strftime("%d/%m %H:%M:%S"), e.user_id, e.name, e.properties.to_json].join("  ") }'
```
