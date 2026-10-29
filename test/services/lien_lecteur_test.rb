require "test_helper"

# Le lecteur de lien (29 octobre) : le titre, la description, la durée ; jamais le réseau interne, jamais une faute pour une page illisible
class LienLecteurTest < ActiveSupport::TestCase
  def page(body, type: "text/html", code: 200, location: nil)
    LienLecteur::Page.new(code: code, content_type: type, body: body, location: location)
  end

  test "une page web donne son titre et sa description" do
    html = "<html><head><title>Dix techniques de présentation orale</title><meta name='description' content='Un article court.'></head></html>"
    lecture = LienLecteur.avec(->(_uri) { page(html) }) { LienLecteur.lire("https://exemple.fr/article") }

    assert lecture.lue?
    assert_equal "Dix techniques de présentation orale", lecture.titre
    assert_equal "Un article court.", lecture.description
    assert_nil lecture.duree_label
    assert_equal "Lien donné : https://exemple.fr/article · Page : « Dix techniques de présentation orale » · Description : Un article court.", lecture.resume
  end

  test "YouTube, Vimeo et Loom passent par oEmbed, qui donne la durée quand il l'a" do
    demandes = []
    lecteur = ->(uri) {
      demandes << uri.to_s
      page({ title: "Ma démo de deux minutes", author_name: "Moi", duration: 127 }.to_json, type: "application/json")
    }
    lecture = LienLecteur.avec(lecteur) { LienLecteur.lire("https://vimeo.com/987654") }
    assert_equal ["https://vimeo.com/api/oembed.json?url=https%3A%2F%2Fvimeo.com%2F987654"], demandes
    assert_equal "Ma démo de deux minutes", lecture.titre
    assert_equal 127, lecture.duree_s
    assert_equal "2 min 07", lecture.duree_label

    demandes.clear
    LienLecteur.avec(lecteur) { LienLecteur.lire("https://youtu.be/abc123") }
    assert_match %r{\Ahttps://www\.youtube\.com/oembed\?format=json&url=https%3A%2F%2Fyoutu\.be%2Fabc123\z}, demandes.first
  end

  test "une redirection est suivie, trois au plus ; une page absente ou en panne reste un lien illisible, jamais une erreur" do
    appels = 0
    lecteur = ->(uri) {
      appels += 1
      uri.path == "/ancien" ? page("", code: 301, location: "https://exemple.fr/nouveau") : page("<title>Nouveau</title>")
    }
    lecture = LienLecteur.avec(lecteur) { LienLecteur.lire("https://exemple.fr/ancien") }
    assert_equal "Nouveau", lecture.titre
    assert_equal 2, appels

    lecture = LienLecteur.avec(->(_uri) { page("", code: 404) }) { LienLecteur.lire("https://exemple.fr/rien") }
    assert_not lecture.lue?
    assert_equal "Lien donné : https://exemple.fr/rien (page illisible pour l'app)", lecture.resume

    lecture = LienLecteur.avec(->(_uri) { raise Net::OpenTimeout }) { LienLecteur.lire("https://exemple.fr/lent") }
    assert_not lecture.lue?

    boucle = ->(_uri) { page("", code: 302, location: "https://exemple.fr/boucle") }
    assert_not LienLecteur.avec(boucle) { LienLecteur.lire("https://exemple.fr/boucle") }.lue?
  end

  test "seules les adresses http et https publiques passent" do
    assert_equal "https://exemple.fr/a?b=1", LienLecteur.normaliser(" https://exemple.fr/a?b=1 ")
    assert_nil LienLecteur.normaliser("javascript:alert(1)")
    assert_nil LienLecteur.normaliser("ftp://exemple.fr/x")
    assert_nil LienLecteur.normaliser("exemple.fr")
    assert_nil LienLecteur.normaliser("")
    assert_nil LienLecteur.lire("mailto:x@y.z")

    assert_not LienLecteur.public_host?("localhost")
    assert_not LienLecteur.public_host?("127.0.0.1")
    assert_not LienLecteur.public_host?("10.0.0.8")
    assert_not LienLecteur.public_host?("169.254.169.254")
    assert LienLecteur.public_host?("93.184.216.34")
  end
end
