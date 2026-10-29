class AddPostponedUntilToSteps < ActiveRecord::Migration[8.1]
  def change
    # « Pas aujourd'hui » (US18) : le créneau choisi pour revenir sur l'étape, sans pénalité.
    add_column :steps, :postponed_until, :datetime
  end
end
