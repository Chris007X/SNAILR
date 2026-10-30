require "test_helper"

# Les comptes (30 octobre) : l'inscription transforme le visiteur anonyme en compte sans rien perdre ; la connexion
# rattache au compte ce qui a été fait sans compte ; l'accord pour les nouvelles est facultatif et daté.
class InscriptionTest < ActionDispatch::IntegrationTest
  # Des mots de passe de test tirés au hasard à chaque lancement : jamais écrits en clair dans le dépôt
  MOT_DE_PASSE = "t-#{SecureRandom.hex(8)}"

  def visiteur_avec_un_defi
    passer_bienvenue(majeur: true)
    visiteur = User.last
    objective = visiteur.objectives.create!(title: "Apprendre le piano", status: :in_progress, principal: true)
    objective.steps.create!(position: 1, title: "Jouer la gamme de do")
    [visiteur, objective]
  end

  test "s'inscrire transforme le visiteur en compte : même personne, mêmes défis, connectée" do
    visiteur, objective = visiteur_avec_un_defi

    get new_user_registration_path(depuis: "compte")
    assert_response :success
    assert_select ".page-title", /Créer mon compte/
    assert_select "input[name=depuis][value=compte]", 1

    assert_no_difference "User.count" do
      post user_registration_path, params: { depuis: "compte",
        user: { first_name: "Camille", email: "Camille@Exemple.fr", password: MOT_DE_PASSE, nouvelles_ok: "0" } }
    end
    assert_redirected_to objectives_path

    visiteur.reload
    assert_nil visiteur.anonymous_token
    assert_equal "camille@exemple.fr", visiteur.email
    assert_equal "Camille", visiteur.first_name
    assert_equal "compte", visiteur.source_inscription
    assert visiteur.inscrit_at
    assert_not visiteur.nouvelles_ok
    assert_nil visiteur.nouvelles_ok_at
    assert_equal visiteur, objective.reload.user

    evenement = Event.where(name: "compte_cree").last
    assert_equal({ "depuis" => "compte", "defis" => 1, "nouvelles" => false }, evenement.properties)

    get compte_path
    assert_select ".account-identity .card-title", "Camille"
    assert_select ".account-identity .card-text", "camille@exemple.fr"
    assert_select ".account-invite", 0
  end

  test "l'accord pour les nouvelles est daté à l'inscription" do
    visiteur, = visiteur_avec_un_defi
    post user_registration_path, params: { user: { first_name: "Sam", email: "sam@exemple.fr", password: MOT_DE_PASSE, nouvelles_ok: "1" } }
    assert visiteur.reload.nouvelles_ok
    assert visiteur.nouvelles_ok_at
  end

  test "les erreurs sont en français, et le visiteur reste visiteur" do
    visiteur, = visiteur_avec_un_defi
    jeton = visiteur.anonymous_token

    post user_registration_path, params: { user: { first_name: "", email: "pas-un-email", password: "abc" } }
    assert_response :unprocessable_entity
    assert_select ".field-error li", text: "Le prénom est à remplir"
    assert_select ".field-error li", text: "L'e-mail n'est pas valide"
    assert_select ".field-error li", text: /Le mot de passe est trop court/
    assert_equal jeton, visiteur.reload.anonymous_token
  end

  test "un e-mail déjà pris propose de se connecter" do
    User.create!(email: "deja@exemple.fr", password: MOT_DE_PASSE, display_name: "Déjà", first_name: "Déjà")
    visiteur_avec_un_defi

    post user_registration_path, params: { user: { first_name: "Alex", email: "deja@exemple.fr", password: MOT_DE_PASSE } }
    assert_response :unprocessable_entity
    assert_select ".field-error li", text: "L'e-mail a déjà un compte"
    assert_select ".field-error a[href=?]", new_user_session_path, text: "Se connecter avec cet e-mail"
  end

  test "se connecter rattache au compte ce qui a été fait sans compte, un seul défi principal" do
    compte = User.create!(email: "lou@exemple.fr", password: MOT_DE_PASSE, display_name: "Lou", first_name: "Lou")
    a_lui = compte.objectives.create!(title: "Courir 5 kilomètres sans m'arrêter", status: :in_progress, principal: true)
    visiteur, objective = visiteur_avec_un_defi

    post user_session_path, params: { user: { email: "lou@exemple.fr", password: MOT_DE_PASSE } }
    assert_redirected_to objectives_path

    assert_equal compte, objective.reload.user
    assert_not objective.principal?, "le défi principal du compte reste le seul"
    assert a_lui.reload.principal?
    assert compte.reload.majeur?
    assert_equal 0, visiteur.reload.objectives.count
    assert Event.where(name: "connexion", user: compte).exists?
  end

  test "un mauvais mot de passe le dit en français" do
    User.create!(email: "lou@exemple.fr", password: MOT_DE_PASSE, display_name: "Lou", first_name: "Lou")
    passer_bienvenue
    post user_session_path, params: { user: { email: "lou@exemple.fr", password: "#{MOT_DE_PASSE}-faux" } }
    assert_response :unprocessable_entity
    assert_select ".field-error", /mot de passe/i
  end

  test "Compte et la spirale invitent un visiteur à créer son compte, après une première étape" do
    visiteur, objective = visiteur_avec_un_defi

    get compte_path
    assert_select ".account-invite a[href=?]", new_user_registration_path(depuis: "compte"), text: "Créer mon compte"
    assert_select ".account-invite a[href=?]", new_user_session_path, text: "Se connecter"

    get objective_path(objective)
    assert_select ".email-invite[hidden]", 1, "pas avant une première étape faite"

    objective.steps.first.complete!
    get objective_path(objective)
    assert_select ".email-invite:not([hidden]) .card-title", "Gardez votre chemin"
    assert_select ".email-invite a[href=?]", new_user_registration_path(depuis: "spirale")
  end

  test "les adresses françaises mènent aux écrans de compte" do
    passer_bienvenue
    get inscription_path
    assert_select ".page-title", /Créer mon compte/
    get connexion_path
    assert_select ".page-title", /Se connecter/
  end
end
