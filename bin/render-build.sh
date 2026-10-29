#!/usr/bin/env bash
# Construction sur Render : gems, assets, migrations.
set -o errexit

bundle install
bin/rails assets:precompile
bin/rails assets:clean
bin/rails db:migrate
