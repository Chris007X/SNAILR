require "test_helper"

# Compte léger par e-mail et lien magique (US09)
class MagicLinksTest < ActionDispatch::IntegrationTest
  include ActionMailer::TestHelper

  setup do
    get root_path
    @user = User.last
    @objective = @user.objectives.create!(title: "Apprendre le piano", status: :in_progress)
    @objective.make_principal!
    @steps = (1..2).map { |n| @objective.steps.create!(position: n, title: "Jouer la gamme numéro #{n}") }
  end

  test "l'invitation à créer son compte n'apparaît qu'après la première étape faite (30 octobre)" do
    get objective_path(@objective)
    assert_select ".email-invite[hidden]", 1

    @steps[0].complete!
    get objective_path(@objective)
    assert_select ".email-invite:not([hidden]) .card-title", "Gardez votre chemin"
    assert_select ".email-invite a", "Créer mon compte"
    assert_select ".email-invite button", "Plus tard"
  end

  test "laisser son e-mail envoie le lien magique, qui rouvre le chemin sans mot de passe" do
    assert_enqueued_emails 1 do
      post magic_link_path, params: { email: "nadia@exemple.fr" }, headers: { "Accept" => "application/json" }
    end
    assert_response :success
    assert_match "nadia@exemple.fr", response.parsed_body["message"]
    assert_equal "nadia@exemple.fr", @user.reload.email
    assert Event.find_by(name: "email_laisse")

    perform_enqueued_jobs
    mail = ActionMailer::Base.deliveries.last
    assert_equal "Votre lien pour retrouver votre chemin", mail.subject
    assert_match "/r/#{@user.relance_token}/ouvrir", mail.body.to_s

    get objective_path(@objective)
    # Laisser son e-mail pour la relance ne crée pas de compte : l'invitation à en créer un reste (30 octobre)
    assert_select ".email-invite .card-title", "Gardez votre chemin"

    # Un autre appareil : le lien remet le visiteur sur sa spirale
    reset!
    get relance_link_path(token: @user.relance_token, action_name: "ouvrir")
    assert_redirected_to root_path
    follow_redirect!
    assert_redirected_to objective_path(@objective)
  end

  test "un e-mail invalide est refusé, et redemander son lien ne révèle rien" do
    post magic_link_path, params: { email: "pas-un-mail" }, headers: { "Accept" => "application/json" }
    assert_response :unprocessable_entity
    assert_nil @user.reload.email

    @user.update!(email: "nadia@exemple.fr")
    assert_enqueued_emails 1 do
      post request_magic_link_path, params: { email: "Nadia@Exemple.fr" }
    end
    assert_redirected_to relance_path

    assert_enqueued_emails 0 do
      post request_magic_link_path, params: { email: "inconnu@exemple.fr" }
    end
    assert_redirected_to relance_path
  end
end
