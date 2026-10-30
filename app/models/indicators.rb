# Les trois indicateurs du dossier (partie 12.2), une requête SQL chacun (partie 15.5).
# Lancement : bin/rails indicateurs
module Indicators
  # Part des visiteurs revenus entre le 5e et le 9e jour après leur première session,
  # parmi ceux inscrits depuis au moins 9 jours.
  RETOUR_7_JOURS = <<~SQL.freeze
    with premiere as (
      select user_id, min(created_at) as j0
      from events
      where name = 'session_ouverte'
      group by user_id
    )
    select
      count(*) filter (where exists (
        select 1 from events e
        where e.user_id = p.user_id
          and e.name = 'session_ouverte'
          and e.created_at between p.j0 + interval '5 days' and p.j0 + interval '9 days'
      ))::float / nullif(count(*), 0) as valeur
    from premiere p
    where p.j0 <= now() - interval '9 days'
  SQL

  # Part des étapes validées parmi celles devenues « en cours » depuis au moins 7 jours.
  # Une étape est en cours depuis la création de l'objectif (étape 1) ou la validation de la précédente.
  TAUX_ETAPES_TERMINEES = <<~SQL.freeze
    with en_cours as (
      select s.done_at,
        case when s.position = 1 then o.created_at
             else lag(s.done_at) over (partition by s.objective_id order by s.position)
        end as depuis
      from steps s
      join objectives o on o.id = s.objective_id
      where s.parent_id is null
    )
    select count(*) filter (where done_at is not null)::float / nullif(count(*), 0) as valeur
    from en_cours
    where depuis is not null and depuis <= now() - interval '7 days'
  SQL

  # Médiane, en secondes, des sessions de plus de 5 secondes.
  DUREE_MEDIANE_SESSION = <<~SQL.freeze
    select percentile_cont(0.5) within group (order by (properties->>'duree_s')::int) as valeur
    from events
    where name = 'session_fermee' and (properties->>'duree_s')::int > 5
  SQL

# Taux de validation des étapes avec une intention (où ou quand) contre sans (US21).
  TAUX_AVEC_INTENTION = <<~SQL.freeze
    select count(*) filter (where s.done_at is not null)::float / nullif(count(*), 0) as valeur
    from steps s
    join intentions i on i.step_id = s.id
    where i.created_at <= now() - interval '7 days'
  SQL

  TAUX_SANS_INTENTION = <<~SQL.freeze
    with en_cours as (
      select s.id, s.done_at,
        case when s.position = 1 then o.created_at
             else lag(s.done_at) over (partition by s.objective_id order by s.position)
        end as depuis
      from steps s
      join objectives o on o.id = s.objective_id
      where s.parent_id is null
    )
    select count(*) filter (where e.done_at is not null)::float / nullif(count(*), 0) as valeur
    from en_cours e
    left join intentions i on i.step_id = e.id
    where i.id is null and e.depuis is not null and e.depuis <= now() - interval '7 days'
  SQL

  QUERIES = {
    "Retour à 7 jours" => RETOUR_7_JOURS,
    "Taux d'étapes terminées" => TAUX_ETAPES_TERMINEES,
    "Durée médiane de session (s)" => DUREE_MEDIANE_SESSION,
    "Étapes terminées avec intention" => TAUX_AVEC_INTENTION,
    "Étapes terminées sans intention" => TAUX_SANS_INTENTION
  }.freeze

  def self.compute
    QUERIES.transform_values { |sql| ActiveRecord::Base.connection.select_value(sql) }
  end

  # Le mode nuit (30 octobre) : les mêmes indicateurs, thème clair (par défaut) contre mode nuit choisi (users.theme_ui)
  PERSONNES_THEME = <<~SQL.freeze
    select count(*) from users where coalesce(theme_ui, 'clair') = :theme
  SQL

  RETOUR_7_JOURS_THEME = <<~SQL.freeze
    with premiere as (
      select e.user_id, min(e.created_at) as j0
      from events e
      join users u on u.id = e.user_id
      where e.name = 'session_ouverte' and coalesce(u.theme_ui, 'clair') = :theme
      group by e.user_id
    )
    select
      count(*) filter (where exists (
        select 1 from events e
        where e.user_id = p.user_id
          and e.name = 'session_ouverte'
          and e.created_at between p.j0 + interval '5 days' and p.j0 + interval '9 days'
      ))::float / nullif(count(*), 0) as valeur
    from premiere p
    where p.j0 <= now() - interval '9 days'
  SQL

  TAUX_ETAPES_TERMINEES_THEME = <<~SQL.freeze
    with en_cours as (
      select s.done_at,
        case when s.position = 1 then o.created_at
             else lag(s.done_at) over (partition by s.objective_id order by s.position)
        end as depuis
      from steps s
      join objectives o on o.id = s.objective_id
      join users u on u.id = o.user_id
      where s.parent_id is null and coalesce(u.theme_ui, 'clair') = :theme
    )
    select count(*) filter (where done_at is not null)::float / nullif(count(*), 0) as valeur
    from en_cours
    where depuis is not null and depuis <= now() - interval '7 days'
  SQL

  DUREE_MEDIANE_SESSION_THEME = <<~SQL.freeze
    select percentile_cont(0.5) within group (order by (e.properties->>'duree_s')::int) as valeur
    from events e
    join users u on u.id = e.user_id
    where e.name = 'session_fermee' and (e.properties->>'duree_s')::int > 5 and coalesce(u.theme_ui, 'clair') = :theme
  SQL

  QUERIES_THEME = {
    "Personnes" => PERSONNES_THEME,
    "Retour à 7 jours" => RETOUR_7_JOURS_THEME,
    "Taux d'étapes terminées" => TAUX_ETAPES_TERMINEES_THEME,
    "Durée médiane de session (s)" => DUREE_MEDIANE_SESSION_THEME
  }.freeze

  # { "clair" => { "Personnes" => 12, ... }, "nuit" => { ... } }
  def self.par_theme
    User::THEMES_UI.index_with do |theme|
      QUERIES_THEME.transform_values do |sql|
        ActiveRecord::Base.connection.select_value(ActiveRecord::Base.sanitize_sql_array([sql, { theme: theme }]))
      end
    end
  end
end
