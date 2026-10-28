require "test_helper"

# Relance au moment choisi (US07) et règles de la partie 17.7
class RelanceSchedulerTest < ActiveSupport::TestCase
  include ActionMailer::TestHelper

  setup do
    # Mercredi 28 octobre 2026, 10 h à Paris
    @now = Time.zone.parse("2026-10-28 10:00")
    @user = User.create!(anonymous_token: SecureRandom.uuid, email: "nadia@exemple.fr",
                         relance_jour: 3, relance_heure: 10, relance_active: true)
    @objective = @user.objectives.create!(title: "Apprendre le piano", status: :in_progress)
    @objective.make_principal!
    @step = @objective.steps.create!(position: 2, title: "Lire la clé de sol", duration_min: 15, kind: "lecture")
    Event.create!(user: @user, name: "session_ouverte", created_at: @now - 2.days)
  end

  test "au créneau choisi, un e-mail part avec la prochaine étape, et pas deux fois dans la semaine" do
    assert_emails 1 do
      assert_equal 1, RelanceScheduler.run(@now)
    end

    mail = ActionMailer::Base.deliveries.last
    assert_equal ["nadia@exemple.fr"], mail.to
    assert_equal "Votre étape 2 vous attend", mail.subject
    assert_match "« Lire la clé de sol », 15 minutes", mail.body.to_s
    assert_match "On la coupe en deux ?", mail.body.to_s
    assert_match "/r/#{@user.relance_token}/fait", mail.body.to_s
    assert_match "Ne plus me relancer", mail.body.to_s
    assert_no_match(/retard|abandon|série/i, mail.body.to_s)

    @user.reload
    assert_equal @step.id, @user.last_relance_step_id
    assert_equal "email", Event.find_by(name: "relance_envoyee").properties["canal"]

    assert_emails 0 do
      assert_equal 0, RelanceScheduler.run(@now + 1.week - 1.day), "pas de relance avant six jours"
    end
  end

  test "hors créneau, ou sans e-mail, ou sans étape en cours, rien ne part" do
    assert_equal 0, RelanceScheduler.run(@now + 1.hour)
    assert_equal 0, RelanceScheduler.run(@now + 1.day)

    @user.update!(email: nil)
    assert_equal 0, RelanceScheduler.run(@now)

    @user.update!(email: "nadia@exemple.fr")
    @step.complete!
    assert_equal 0, RelanceScheduler.run(@now)
  end

  test "jamais deux relances sur la même étape sans une action entre les deux" do
    RelanceScheduler.run(@now)

    assert_equal 0, RelanceScheduler.run(@now + 1.week), "même étape, aucune action"

    Event.create!(user: @user, name: "pas_aujourdhui", created_at: @now + 2.days)
    assert_equal 1, RelanceScheduler.run(@now + 1.week), "une action a eu lieu"
  end

  test "le créneau posé sur l'étape déclenche la relance, hors créneau hebdomadaire" do
    @step.update!(postponed_until: @now + 1.day + 9.hours)

    assert_equal 1, RelanceScheduler.run(@now + 1.day + 9.hours + 20.minutes)
  end

  class FakeShrinker
    class << self
      attr_accessor :result, :max_minutes
    end

    def initialize(_step, max_minutes: 15)
      self.class.max_minutes = max_minutes
    end

    def call = self.class.result
  end

  test "après dix jours sans session, une étape de cinq minutes s'insère et l'e-mail passe en mode reprise (US19)" do
    Event.where(user: @user, name: "session_ouverte").update_all(created_at: @now - 12.days)
    FakeShrinker.result = StepShrinker::Result.new(step: { title: "Lire une minute sur la clé de sol", duration_min: 5, kind: "action" }, attempts: 1, raw: "{}")
    RelanceScheduler.shrinker_class = FakeShrinker

    RelanceScheduler.run(@now)

    assert_equal 5, FakeShrinker.max_minutes
    assert_equal ["Lire une minute sur la clé de sol", "Lire la clé de sol"], @objective.top_steps.sorted.pluck(:title)
    mail = ActionMailer::Base.deliveries.last
    assert_equal "Une étape de cinq minutes vous attend", mail.subject
    assert_match "rentrer dans le bain", mail.body.to_s
    assert_match "« Lire une minute sur la clé de sol »", mail.body.to_s
    assert_no_match(/absen|retard|abandon/i, mail.body.to_s)
    assert_equal true, Event.find_by(name: "reparation_proposee").properties["mode_reprise"]
  ensure
    RelanceScheduler.shrinker_class = StepShrinker
  end

  test "en mode reprise, si l'IA ne trouve pas, l'étape en cours est relancée telle quelle" do
    Event.where(user: @user, name: "session_ouverte").update_all(created_at: @now - 12.days)
    FakeShrinker.result = StepShrinker::Result.new(step: nil, attempts: 2, raw: "?", error: "réponse illisible")
    RelanceScheduler.shrinker_class = FakeShrinker

    assert_equal 1, RelanceScheduler.run(@now)
    assert_equal 1, @objective.top_steps.count
    assert_match "« Lire la clé de sol »", ActionMailer::Base.deliveries.last.body.to_s
  ensure
    RelanceScheduler.shrinker_class = StepShrinker
  end
end
