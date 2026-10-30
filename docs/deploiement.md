# Déploiement et test sur téléphone

Mis à jour le 29 octobre 2026, après une répétition complète en local : base vierge, `db:migrate`, démarrage en mode production, compilation des assets.

## Ce que je peux faire, ce que vous devez faire

Je peux préparer, vérifier et corriger le dépôt. Je ne peux pas créer vos comptes, poser vos clés ni acheter un nom de domaine : ces quatre gestes sont à vous, dans cet ordre.

1. **Un compte Render** (render.com), relié à GitHub avec l'accès au dépôt `Chris007X/SNAILR`.
2. **Une clé Gemini** : celle de votre `.env` local convient (`GEMINI_API_KEY`).
3. **Un compte Resend** (resend.com) et une clé d'API. Sans domaine vérifié, Resend n'envoie qu'à l'adresse de votre compte, depuis `onboarding@resend.dev` : suffisant pour tester seul. Pour écrire à de vraies personnes, il faut un nom de domaine et deux enregistrements DNS (SPF et DKIM) que Resend affiche.
4. **Choisir la branche** à déployer : `mvp/plan-21-stories` aujourd'hui, `master` après fusion.

## Déployer, en dix minutes

1. Sur Render, « New » puis « Blueprint », choisir le dépôt et la branche. Render lit `render.yaml` : un service web gratuit et une base Postgres gratuite. Les tâches de fond (découpages des défis libres, relances, nettoyage) tournent dans le même processus que le web (`SOLID_QUEUE_IN_PUMA=1`), car Render n'a pas de worker gratuit.
2. Renseigner les variables marquées `sync: false` quand Render les demande :
   - `APP_HOST` : l'adresse publique, `snailr.onrender.com` (ou votre domaine). Elle sert aux liens des e-mails.
   - `GEMINI_API_KEY`.
   - `RESEND_API_KEY` et `MAIL_FROM` (`SnailR <onboarding@resend.dev>` pour tester sans domaine, puis `SnailR <relance@votre-domaine.fr>`). Sans elles, tout marche sauf les e-mails.
3. Le premier déploiement lance `bin/render-build.sh` : gems, assets, migrations (jamais les données de démonstration).
4. Vérifier `https://<APP_HOST>/up` : doit répondre 200. Puis ouvrir l'adresse sur un téléphone.

À chaque `git push` sur la branche choisie, Render redéploie.

## Tester sur un vrai téléphone

- iPhone (Safari) et Android (Chrome) : ouvrir l'adresse, passer l'entrée, lancer un défi du catalogue (spirale immédiate) puis un défi libre (deux secondes environ).
- Installer la PWA : Safari, bouton Partager, « Sur l'écran d'accueil » ; Chrome, menu, « Installer l'application ». L'icône 🌀 apparaît, l'app s'ouvre sans barre d'adresse.
- Toucher le point 1, « Je commence », laisser tourner le minuteur, « C'est fait » : la fête, puis « Où et quand ».
- Laisser son e-mail à la visite suivante, puis régler la relance dans Compte et vérifier la réception.
- Partager un défi avec l'icône : la feuille de partage du téléphone s'ouvre.

## Limites de l'offre gratuite, et quoi faire

| Limite | Effet | Parade |
| --- | --- | --- |
| Le service s'endort après 15 minutes sans visite | 30 secondes de réveil ; les relances horaires ne partent que s'il est réveillé | Ouvrir l'adresse cinq minutes avant un test ; pour les relances, un ping gratuit toutes les dix minutes (cron-job.org) sur `/up`, ou le worker payant décrit en commentaire dans `render.yaml` |
| La base Postgres gratuite est supprimée après 30 jours | Perte des données | Avant trente jours : passer la base en offre payante, ou créer une base gratuite chez Neon et la mettre en `DATABASE_URL` (elle n'expire pas) |
| 512 Mo de mémoire | Suffisant pour Puma en un processus et Solid Queue | Garder `WEB_CONCURRENCY=1` |

## Variables d'environnement

| Variable | Rôle | Obligatoire |
| --- | --- | --- |
| `DATABASE_URL` | Postgres, fournie par Render (ou Neon) | Oui |
| `SECRET_KEY_BASE` | Générée par Render | Oui |
| `SOLID_QUEUE_IN_PUMA` | Tâches de fond dans le processus web : actives par défaut en production depuis le 30 octobre, `0` les retire quand un worker séparé s'en charge | Non |
| `APP_HOST` | Adresse publique pour les liens | Oui |
| `GEMINI_API_KEY` | Découpage, « + simple », sous-étapes, aide aux réponses | Oui |
| `RESEND_API_KEY` | Envoi des e-mails (SMTP Resend) | Pour les e-mails |
| `MAIL_FROM` | Expéditeur des e-mails | Pour les e-mails |
| `SEED_DEMO` | `1` pour charger les données de démonstration (elles effacent tout) | Jamais en production |

## Ce qui a été vérifié en local, en mode production

- Une base vierge plus `bin/rails db:migrate` donne toutes les tables, dont celles de Solid Queue, Solid Cable et Solid Cache.
- L'app démarre avec l'adaptateur Solid Queue, le cache Solid Cache et l'envoi SMTP.
- Les assets se compilent (`assets:precompile`).
- `/up` n'est pas redirigé vers https, pour la vérification de santé de Render.

## Tout de suite, sans déploiement : le Wi-Fi de la maison

```bash
bin/rails server -b 0.0.0.0 -p 3000
```

Sur un téléphone connecté au même Wi-Fi, ouvrir `http://<adresse du Mac>:3000` (`ipconfig getifaddr en0`). Tout se teste ainsi, sauf l'installation en PWA et le partage natif, qui exigent une adresse en `https`.
