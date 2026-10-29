require "test_helper"

# « Pas aujourd'hui » (US18) : calcul des trois créneaux
class StepPostponeTest < ActiveSupport::TestCase
  include ApplicationHelper

  test "demain soir, c'est le lendemain à 19 h" do
    now = Time.zone.parse("2026-10-28 15:00")
    assert_equal Time.zone.parse("2026-10-29 19:00"), Step.slot_time("demain_soir", now: now)
  end

  test "samedi matin, c'est le prochain samedi à 10 h, jamais aujourd'hui" do
    wednesday = Time.zone.parse("2026-10-28 15:00")
    assert_equal Time.zone.parse("2026-10-31 10:00"), Step.slot_time("samedi_matin", now: wednesday)

    saturday = Time.zone.parse("2026-10-31 08:00")
    assert_equal Time.zone.parse("2026-11-07 10:00"), Step.slot_time("samedi_matin", now: saturday)
  end

  test "je choisis prend la date saisie, et un créneau passé est refusé" do
    user = User.create!(anonymous_token: SecureRandom.uuid)
    step = user.objectives.create!(title: "Courir").steps.create!(position: 1, title: "Marcher dix minutes")

    future = 2.days.from_now.change(min: 0)
    step.postpone!("je_choisis", future.strftime("%Y-%m-%dT%H:%M"))
    assert_equal future.to_i, step.reload.postponed_until.to_i
    assert step.postponed?

    assert_raises(ArgumentError) { step.postpone!("je_choisis", 1.day.ago.strftime("%Y-%m-%dT%H:%M")) }
    assert_raises(ArgumentError) { step.postpone!("jamais") }
  end

  test "le créneau s'écrit en français, sans mot de retard" do
    assert_equal "dimanche 1er novembre à 10 h", slot_label(Time.zone.parse("2026-11-01 10:00"))
    assert_equal "jeudi 29 octobre à 19 h", slot_label(Time.zone.parse("2026-10-29 19:00"))
    assert_equal "jeudi 29 octobre à 8 h 30", slot_label(Time.zone.parse("2026-10-29 08:30"))
  end
end
