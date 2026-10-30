module ApplicationHelper
  # Le titre d'une page (30 octobre) : grand, en Sora, dans l'esprit du titre de l'accueil. Le possessif (« Mes », « Mon »)
  # en léger, le nom en gras dans le dégradé vert : « Mes défis », « Mon compte » ; sans possessif, tout en gras.
  POSSESSIFS = %w[Mes Mon Ma].freeze

  def titre_de_page(texte, lien: nil)
    premier, reste = texte.split(" ", 2)
    morceaux = if reste && POSSESSIFS.include?(premier)
      [tag.span(premier, class: "page-title-light"), tag.span(reste, class: "page-title-strong")]
    else
      [tag.span(texte, class: "page-title-strong")]
    end
    contenu = safe_join(morceaux, " ")
    tag.p(lien ? link_to(contenu, lien, class: "kicker-link") : contenu, class: "screen-kicker page-title")
  end

  # Le logo (29 octobre) : la spirale de SnailR dessinée, dans le dégradé vert pomme des boutons, à la place de l'emoji 🌀.
  # Sa taille suit la taille de texte de son parent (1em), comme l'emoji avant elle.
  LOGO_PATH = begin
    tours = 2.3
    (0..140).map do |i|
      t = i / 140.0 * tours * 2 * Math::PI
      r = 1.6 + 8.0 * t / (2 * Math::PI)
      x = 24 + r * Math.cos(t + Math::PI)
      y = 24 + r * Math.sin(t + Math::PI)
      "#{i.zero? ? "M" : "L"}#{x.round(2)} #{y.round(2)}"
    end.join(" ")
  end

  def logo_spirale(css_class: "logo-spirale")
    id = "logo-degrade-#{SecureRandom.hex(4)}"
    tag.svg(class: css_class, viewBox: "0 0 48 48", width: "1em", height: "1em", aria: { hidden: true }, focusable: "false") do
      tag.defs do
        tag.linearGradient(id: id, x1: "0", y1: "0", x2: "1", y2: "1") do
          safe_join([tag.stop(offset: "0%", "stop-color": "#B4E05A"), tag.stop(offset: "50%", "stop-color": "#86C232"), tag.stop(offset: "100%", "stop-color": "#5F9B16")])
        end
      end +
        tag.path(d: LOGO_PATH, fill: "none", stroke: "url(##{id})", "stroke-width": 3.6, "stroke-linecap": "round", "stroke-linejoin": "round")
    end
  end
  # Spirale de l'écran d'attente : même calcul que spiral_controller.js (5 tours, r = maxR·e^(-0,17·(5·2π - t)),
  # angle π - t, centre et rayon d'un cadre de 300 px), pour que l'attente se fonde dans la spirale qui arrive.
  # Les étapes sont réparties sur la longueur : la première au bout extérieur, la dernière au centre.
  SPIRAL_BOX = 300
  # Cinq étapes : 1 à gauche, 2 en haut, 3 en bas à droite, 4 en bas à gauche, 5 au centre (même table que spiral_controller.js)
  SPIRAL_FRACTIONS_5 = [1.0, 0.75, 0.5, 0.4, 0.0].freeze

  def spiral_fractions(steps_count)
    return SPIRAL_FRACTIONS_5 if steps_count == 5

    (0...steps_count).map { |i| steps_count > 1 ? (steps_count - 1 - i).to_f / (steps_count - 1) : 0.5 }
  end

  def loading_spiral(steps_count = 5, scale: 1.0)
    turns = 5
    samples = 400
    base_r = SPIRAL_BOX * 0.47
    max_r = base_r * scale
    # Même décalage du centre que spiral_controller.js, calculé sur le rayon non réduit pour que les deux spirales partagent leur centre
    cx = SPIRAL_BOX / 2.0 + 0.2 * base_r + 13
    cy = SPIRAL_BOX / 2.0 + 0.13 * base_r + 6
    full = turns * 2 * Math::PI
    pts = (0..samples).map do |i|
      t = i.to_f / samples * full
      r = max_r * Math.exp(-0.17 * (full - t))
      [cx + r * Math.cos(Math::PI - t), cy + r * Math.sin(Math::PI - t)]
    end
    cum = [0.0]
    pts.each_cons(2) { |(x1, y1), (x2, y2)| cum << cum.last + Math.hypot(x2 - x1, y2 - y1) }
    total = cum.last
    fractions = spiral_fractions(steps_count)
    dots = (0...steps_count).map do |i|
      frac = fractions[i]
      j = cum.index { |v| v >= frac * total } || pts.size - 1
      { position: i + 1, x: pts[j][0].round(1), y: pts[j][1].round(1), frac: frac }
    end
    { path: "M " + pts.map { |x, y| "#{x.round(1)} #{y.round(1)}" }.join(" L "), dots: dots }
  end

  # Typologie des étapes (US20, partie 17.4 du dossier)
  KIND_LABELS = {
    "action" => "Action",
    "defi" => "Défi minuté",
    "lecture" => "Lecture courte",
    "quiz" => "Quiz",
    "preuve" => "Preuve",
    "pause" => "Pause",
    "reponse" => "Réponse"
  }.freeze

  def kind_label(kind)
    KIND_LABELS[kind.to_s]
  end

  # « 45 min », « 1 h 15 », « 2 h » : une durée totale, en mots (30 octobre, aperçu du parcours)
  def duree_label(minutes)
    minutes = minutes.to_i
    return "#{minutes} min" if minutes < 60

    heures, reste = minutes.divmod(60)
    reste.zero? ? "#{heures} h" : "#{heures} h #{reste.to_s.rjust(2, "0")}"
  end

  # « Action · 15 min », ou « Pause » seule quand il n'y a pas de durée
  def step_meta(step)
    [kind_label(step.kind), (step.duration_min.to_i.positive? ? "#{step.duration_min} min" : nil)].compact.join(" · ")
  end

  DAYS = %w[dimanche lundi mardi mercredi jeudi vendredi samedi].freeze
  MONTHS = %w[janvier février mars avril mai juin juillet août septembre octobre novembre décembre].freeze

  # « le mardi à 10 h » (US07)
  def relance_slot_label(user)
    return "" unless user.relance_jour && user.relance_heure

    "le #{User::DAY_NAMES[user.relance_jour]} à #{user.relance_heure} h"
  end

  # « samedi 1er novembre »
  def day_label(time)
    time = time.in_time_zone
    day = time.day == 1 ? "1er" : time.day.to_s
    "#{DAYS[time.wday]} #{day} #{MONTHS[time.month - 1]}"
  end

  # « samedi 1er novembre à 10 h », sans jamais parler de retard (US18)
  def slot_label(time)
    time = time.in_time_zone
    hour = time.min.zero? ? "#{time.hour} h" : "#{time.hour} h #{format('%02d', time.min)}"
    "#{day_label(time)} à #{hour}"
  end
end
