require "test_helper"

class ObjectiveTest < ActiveSupport::TestCase
  # test "the truth" do
  #   assert true
  # end

  test "le défi prend une majuscule à sa première lettre, accent compris, sans toucher au reste (29 octobre)" do
    user = User.create!(anonymous_token: SecureRandom.uuid)
    assert_equal "Marcher trente minutes chaque jour", user.objectives.create!(title: "  marcher trente   minutes chaque jour ").title
    assert_equal "Écrire une lettre à Léa", user.objectives.create!(title: "écrire une lettre à Léa").title
    assert_equal "Apprendre le piano", user.objectives.create!(title: "Apprendre le piano").title
    assert_equal "Apprendre à jongler", Proposition.new(title: "apprendre à jongler").title
  end
end
