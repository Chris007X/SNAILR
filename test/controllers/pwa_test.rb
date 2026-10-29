require "test_helper"

# PWA minimale : manifeste et service worker servis, lien dans la page.
class PwaTest < ActionDispatch::IntegrationTest
  test "le manifeste décrit SnailR" do
    get pwa_manifest_path(format: :json)

    assert_response :success
    manifest = response.parsed_body
    assert_equal "SnailR", manifest["name"]
    assert_equal "/", manifest["start_url"]
    assert_equal "standalone", manifest["display"]
    assert_equal "512x512", manifest["icons"].first["sizes"]
  end

  test "le service worker est servi en JavaScript" do
    get pwa_service_worker_path(format: :js)

    assert_response :success
    assert_match "fetch", response.body
  end

  test "la page pointe vers le manifeste" do
    get bienvenue_path

    assert_select "link[rel=manifest][href=?]", "/manifest.json"
    assert_select "meta[name=theme-color]"
  end
end
