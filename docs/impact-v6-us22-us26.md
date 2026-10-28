# Dossier v6 : ce que US22 à US26 changent dans l'existant

28 octobre 2026, au soir. Lu avant de coder, comme demandé. Ordre proposé par Christophe : US26, US22, US25, US23, US24, puis US15 et US17. Rappels tenus : la spirale n'est pas retouchée ; US24 crée le type « réponse », la table `reponses`, un appel par envoi, trois au plus ; menu cible : le mot SnailR mène à l'accueil, puis Mes objectifs, Réalisations, Relance, Compte.

## Vue d'ensemble

| Story | Menu | Accueil | Prompt | Base | Autre chose qui bouge |
| --- | --- | --- | --- | --- | --- |
| US26 Accueil | Le mot « SnailR » devient un lien sur chaque écran ; « Nouvel objectif » reste et mène à l'accueil | Nouvel écran `/accueil` : saisie + recherche + lien Mes objectifs. La racine `/` garde la règle Q1 | — | — | Message à 5 objectifs ouverts |
| US22 Recherche | — | Barre de recherche avec libellé, 6 catégories, 18 objectifs rédigés à la main | — | `objectives.categorie` ; liste dans un fichier YAML, pas en table | Saisie libre inchangée |
| US25 Réalisations | Entrée « Réalisations » | — | — | — (lit `steps.done_at`, puis `reponses` après US24) | Page nouvelle, Mes objectifs inchangé |
| US23 Réordonner | — | — | — | Aucune colonne : `position` existe. Événement `ordre_modifie` | Écran « Ordre des étapes », message 30 minutes avec « Trop gros » |
| US24 Réponse | — | — | **Oui** : type « reponse », champs attendus et libellés, consigne sans papier | `steps.champs` (jsonb), table `reponses`, 3 événements | Fenêtre de l'étape, carte de l'étape en cours, Compte, Réalisations |
| US15 Explorer (réduit) | Entrée « Explorer » (sixième, ou dans l'accueil) | Réutilise US22 | — | `objectives.partage` + consentement par objectif | Jamais un mineur |
| US17 Offres | — | — | — | Table `offres` vide, accord dans Compte | Après décembre, mécanisme seul |

## US26 — Accueil et retour depuis tout écran (1 h)

**Ce qui existe.** La racine `/` applique la règle Q1 : spirale de l'objectif principal s'il est ouvert, sinon la saisie. Le menu est un bouton « Menu » avec Mes objectifs, Nouvel objectif, Relance, Compte. Le mot « SnailR » n'est pas un lien. À 5 objectifs ouverts, la saisie refuse avec « Vous avez déjà 5 objectifs en cours. Terminez-en un avant d'en ouvrir un autre ».

**Ce qui change.**
- Un écran `/accueil` qui réunit la saisie (US01), la recherche (US22, vide tant qu'elle n'est pas livrée) et un lien « Mes objectifs ». Le mot « SnailR », en haut à gauche de chaque écran (saisie, spirale, sous-spirale, Mes objectifs, Relance, Compte, Réalisations), devient ce lien, avec le focus visible.
- La racine `/` **garde la règle Q1** : au retour sur l'app, la spirale du principal. Cliquer SnailR pendant l'usage mène toujours à l'accueil. Les deux coexistent sans conflit.
- Message à 5 objectifs : « Vous avez 5 objectifs ouverts. Terminez-en un ou changez d'objectif principal. », sur la saisie et sur Mes objectifs.
- Créer un objectif ne touche pas aux autres : déjà le cas, sauf le principal qui change (US13). À garder.

**Base, prompt** : rien.

## US22 — Barre de recherche et catégories (3 h)

**Ce qui existe.** Un seul champ libre sur la saisie. Aucune catégorie, aucune liste.

**Ce qui change.**
- Sur l'accueil, au-dessus de la saisie : une barre de recherche avec libellé visible (« Chercher un objectif ») et autocomplétion sur 6 catégories et 18 objectifs prédéfinis (3 par catégorie, premier jet par Claude Code, relu et réécrit par Christophe avant mise en ligne, règle du lot 5). Choisir une catégorie affiche ses objectifs ; choisir un objectif remplit la saisie et lance le découpage normal : un seul appel, rien de nouveau côté IA. Aucun résultat : « Aucun objectif trouvé. Écrivez le vôtre. »
- Accessibilité : motif « combobox » au clavier (flèches, Entrée, Échap), résultats annoncés au lecteur d'écran.
- **Base** : la liste vit dans `config/objectifs_recommandes.yml` (facile à relire et réécrire, pas de table à administrer). Une colonne `objectives.categorie` est posée dès maintenant, remplie quand l'objectif vient de la liste : US15 et US17 en ont besoin. Événement `objectif_recommande_choisi` (déjà réservé) avec la catégorie et la source « app ».

**Prompt, menu** : rien.

## US25 — Page Réalisations (3 h)

**Ce qui existe.** Mes objectifs (US14) : par objectif, « 2 sur 5 étapes faites », jauge, date de la dernière étape. Les étapes faites ne sont pas listées.

**Ce qui change.**
- Nouvelle page `/realisations`, entrée « Réalisations » dans le menu (entre Mes objectifs et Relance). Par objectif : intitulé, « 2 sur 5 » en texte et en jauge, la liste des étapes faites avec leur date, et la réponse donnée quand l'étape était de type réponse (vide tant que US24 n'est pas livrée). Les objectifs terminés regroupés en bas. Les étapes à faire ne sont pas détaillées : la page regarde derrière (F36). Aucun classement, aucune jauge qui baisse.
- Mes objectifs reste la vue de pilotage, inchangée.

**Base, prompt** : rien. La page lit `steps.done_at` ; les sous-étapes faites s'affichent sous leur étape.

## US23 — Réordonner les étapes non faites (2 h)

**Ce qui existe.** L'ordre est la colonne `position`. L'étape en cours est la première non faite. « Trop gros » et « Redécouper » insèrent des étapes en décalant les positions. La spirale (canvas) et « Tout le chemin » lisent cet ordre.

**Ce qui change.**
- Un écran « Ordre des étapes », atteint depuis « Tout le chemin » par un bouton « Changer l'ordre ». Liste des étapes, les faites figées en haut (F05), les autres avec « Monter » et « Descendre », tout au clavier ; glisser-déposer en bonus.
- Règle : l'étape placée en tête des non faites devient l'étape en cours. Si elle dépasse 30 minutes : « Cette étape fait 45 minutes. On la coupe en deux ? » avec « Trop gros » (déjà en place). Événement `ordre_modifie` à ajouter aux noms.
- **La spirale n'est pas touchée** : elle redessine les points dans l'ordre des positions, c'est déjà ce qu'elle fait au chargement.
- Même règle sur une sous-spirale (les positions sont par niveau depuis US11).

**Base, prompt, menu** : rien.

## US24 — Répondre à une étape dans sa fenêtre (6 h)

Le plus gros chantier, et le seul qui touche le prompt.

**Ce qui existe.** Six types d'étapes (action, défi, lecture, quiz, preuve, pause). La fenêtre d'une étape montre son détail ; « C'est fait » est sur la carte de l'étape en cours, sous la spirale (maquette Nacre). Un appel à l'IA par objectif, un par « Trop gros », un par redécoupage.

**Ce qui change.**
- **Prompt de découpage (15.4)** : septième type « reponse ». Pour ce type, le découpage renvoie `champs` (1 à 3 libellés, par exemple « Compétence 1 », « Compétence 2 », « Compétence 3 ») et la consigne ne parle jamais de papier. Contrôle côté serveur : 1 à 3 champs, libellés de 2 à 60 caractères. L'étape 1 reste action ou quiz. Les prompts de « Trop gros » et de redécoupage ne produisent pas de « reponse » (une petite étape reste une action).
- **Base** : `steps.champs` (jsonb, les libellés) et la table `reponses` (étape, contenus par champ, verdict « aidee » ou « acceptee », texte de l'aide, horodatage), jamais effacée, qui nourrit Réalisations. Trois événements à ajouter : `reponse_envoyee`, `reponse_aidee`, `reponse_acceptee`.
- **Fenêtre de l'étape** (la fenêtre existante, type réponse seulement) : un champ par libellé, 500 caractères chacun, « Envoyer ma réponse ». Focus piégé, Échap ferme, focus rendu : la fenêtre Bootstrap le fait déjà. Attente « Je lis votre réponse » pendant l'appel.
- **Carte de l'étape en cours** : pour une étape réponse, « C'est fait » est remplacé par « Répondre » tant que la réponse n'est pas acceptée. « Passer à la suite » apparaît après deux aides et fait exactement ce que fait « C'est fait » : l'utilisateur garde la main. « Trop gros » et « Pas aujourd'hui » restent.
- **Nouveau service** `ReponseHelper` : un appel par envoi, trois au plus par étape (compteur en base). Réponse suffisante : l'étape passe par le même chemin que « C'est fait » (`etape_validee`, clôture, points en B, étape suivante). Sinon, le LLM n'écrit jamais « faux » ni « refusé » : il reformule la consigne, donne un exemple ou pose une question, et le texte de l'utilisateur reste dans les champs. Contrôle côté serveur du vocabulaire interdit sur la sortie du LLM, avec un texte de repli neutre si elle le contient.
- **Compte** : mention « Vos réponses aux étapes sont envoyées au fournisseur du LLM, sans identifiant ».
- **Réalisations** (US25) : affiche la réponse acceptée sous l'étape.
- **Point à savoir** : le critère « 8 s maximum » a le même sort que celui de US02. Gemini répond en 10 à 15 s aujourd'hui. Le message d'attente rend ce délai supportable ; changer de modèle tient en une ligne.

## US15 — Explorer, réduit (2 h au lieu de 4)

**Ce qui existe.** Rien.

**Ce qui change.** « Explorer » réutilise la recherche et les catégories de US22 et y ajoute les objectifs partagés par d'autres utilisateurs. Pour cela : colonne `objectives.partage` (déjà dans le schéma cible 15.3) et une case « Partager mon objectif, anonymement » **par objectif**, sur la carte de Mes objectifs. Jamais proposée à une personne mineure, et un objectif partagé n'affiche que son intitulé. Choisir un objectif partagé lance le découpage normal. Entrée « Explorer » : dans l'accueil (un lien sous la recherche) plutôt qu'une sixième entrée de menu, pour rester à quatre.

## US17 — Offres partenaires (inchangé)

Après décembre, mécanisme seul : table `offres` vide, seuil de points, accord explicite dans Compte, mineurs exclus. Rien n'est inventé.

## Ce que je ne change pas

- La spirale, son dessin et son canvas.
- La règle Q1 sur la racine.
- Les prompts de « Trop gros » et de redécoupage.
- Le planning du dossier (14.2) propose de reporter US11 et US21 après le test A/B : elles sont déjà livrées, rien à reporter.

## Décisions à confirmer avant de coder

1. **Accueil** : `/` garde Q1, le mot SnailR mène à `/accueil`. D'accord ?
2. **Liste des objectifs** : fichier YAML relu par Christophe, plus `objectives.categorie`. D'accord ?
3. **Ordre des étapes** : écran à part, atteint depuis « Tout le chemin ». D'accord ?
4. **Étape réponse** : « Répondre » remplace « C'est fait » jusqu'à l'acceptation ou « Passer à la suite ». D'accord ?
5. **Partage (US15)** : case par objectif sur Mes objectifs, « Explorer » dans l'accueil. D'accord ?
