# Déploiement et test sur téléphone

## Tout de suite, sans déploiement : le Wi-Fi de la maison

Le serveur de développement écoute sur toutes les interfaces quand on le lance ainsi :

```bash
bin/rails server -b 0.0.0.0 -p 3000
```

Sur un téléphone connecté au même Wi-Fi, ouvrir `http://<adresse du Mac>:3000` (l'adresse s'obtient avec `ipconfig getifaddr en0`). Tout le parcours se teste ainsi, sauf l'installation en PWA et les notifications, qui exigent une adresse en `https`.

## Pour le test de décembre : Render

Le fichier `render.yaml` décrit un service web Rails, un worker pour les relances (Solid Queue, `bin/jobs`) et une base Postgres, tous en offre gratuite. Étapes :

1. Sur render.com, « New » puis « Blueprint », choisir le dépôt `Chris007X/SNAILR` et la branche à déployer. Render lit `render.yaml`.
2. Renseigner les variables marquées `sync: false` :
   - `APP_HOST` : l'adresse publique, par exemple `snailr.onrender.com` (sert aux liens des e-mails).
   - `GEMINI_API_KEY` : la clé Gemini du découpage.
   - `RESEND_API_KEY` et `MAIL_FROM` : pour les relances et les liens magiques. Sans elles, l'app marche mais aucun e-mail ne part.
3. Le premier déploiement lance `bin/render-build.sh` : gems, assets, migrations.
4. Ouvrir `https://<APP_HOST>/up` : doit répondre 200. Puis l'adresse elle-même sur un téléphone : l'icône d'installation apparaît, la PWA s'installe.

Ce qui dort sur l'offre gratuite : le service web s'endort après quinze minutes sans visite et met une trentaine de secondes à se réveiller. Pour un test utilisateur, ouvrir l'adresse cinq minutes avant.

## Variables d'environnement

| Variable | Rôle | Obligatoire |
| --- | --- | --- |
| `DATABASE_URL` | Postgres, fournie par Render | Oui |
| `SECRET_KEY_BASE` | Générée par Render | Oui |
| `APP_HOST` | Adresse publique pour les liens | Oui |
| `GEMINI_API_KEY` | Découpage, « Trop gros », réponses | Oui |
| `RESEND_API_KEY` | Envoi des e-mails (SMTP Resend) | Pour les relances |
| `MAIL_FROM` | Expéditeur des e-mails | Pour les relances |

## Heroku, si vous préférez

Même application, mêmes variables. Un `Procfile` suffirait : `web: bundle exec puma -C config/puma.rb` et `worker: bin/jobs`, plus l'add-on Postgres. Je peux l'écrire sur demande.
