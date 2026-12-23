#!/usr/bin/env bash
# Runs the hook as the Buildkite agent does: the published image, against a stand-in for cPanel on this machine.
#   tests/run.sh <a checkout of arabyhost/cpanel-deploy, which has the stand-in>
set -euo pipefail
hook=$(cd "$(dirname "$0")/.." && pwd)/hooks/post-command
work=$(mktemp -d)
address=$(docker network inspect bridge -f '{{(index .IPAM.Config 0).Gateway}}')

refused() { if "$@"; then echo "this had to fail: $*" >&2; exit 1; fi; }

mkdir -p "$work/home/public_html" "$work/site/dist/assets" "$work/bin"
echo old > "$work/home/public_html/index.html"
echo photo > "$work/home/public_html/photo.jpg"
echo new > "$work/site/dist/index.html"
echo app > "$work/site/dist/assets/app.js"
echo map > "$work/site/dist/assets/app.js.map"
echo draft > "$work/site/dist/draft.html"

openssl req -x509 -newkey rsa:2048 -nodes -days 2 -subj "/CN=$address" -addext "subjectAltName=IP:$address" -keyout "$work/key.pem" -out "$work/cert.pem" 2> /dev/null
(cd "$1" && go build -o "$work/serve" ./internal/standin/serve)
"$work/serve" "$address:2083" "$work/cert.pem" "$work/key.pem" "$work/home" &
serve=$!
trap 'kill "$serve"' EXIT
# the published image, with the stand-in's certificate as the one it trusts
printf 'FROM ghcr.io/arabyhost/cpanel-deploy:1\nCOPY cert.pem /etc/ssl/certs/ca-certificates.crt\n' | docker build -q -t cpanel-deploy:test -f - "$work"

export BUILDKITE_PLUGIN_CPANEL_DEPLOY_HOST=$address BUILDKITE_PLUGIN_CPANEL_DEPLOY_USERNAME=demo BUILDKITE_PLUGIN_CPANEL_DEPLOY_SOURCE=dist
export BUILDKITE_PLUGIN_CPANEL_DEPLOY_EXCLUDE_0='*.map' BUILDKITE_PLUGIN_CPANEL_DEPLOY_EXCLUDE_1=draft.html BUILDKITE_PLUGIN_CPANEL_DEPLOY_IMAGE=cpanel-deploy:test
cd "$work/site"

echo '=== a failed command deploys nothing'
BUILDKITE_COMMAND_EXIT_STATUS=1 CPANEL_TOKEN=TESTTOKEN "$hook"
test "$(cat "$work/home/public_html/index.html")" = old

echo '=== no token'
refused env CPANEL_TOKEN='' "$hook" 2> "$work/said"
grep -q 'set CPANEL_TOKEN on the agent' "$work/said"

echo '=== a wrong token fails the step'
refused env CPANEL_TOKEN=WRONG "$hook"
test "$(cat "$work/home/public_html/index.html")" = old

echo '=== a deploy'
BUILDKITE_COMMAND_EXIT_STATUS=0 CPANEL_TOKEN=TESTTOKEN "$hook" | tee "$work/said"
refused grep -q TESTTOKEN "$work/said"
cd "$work/home/public_html"
test "$(cat index.html)" = new
test "$(cat assets/app.js)" = app
test "$(cat photo.jpg)" = photo
test ! -e assets/app.js.map
test ! -e draft.html

echo '=== the token as a Buildkite secret, to another folder'
# shellcheck disable=SC2016
printf '#!/usr/bin/env bash\n[[ "$*" == "secret get cpanel-token" ]] && echo TESTTOKEN\n' > "$work/bin/buildkite-agent"
chmod +x "$work/bin/buildkite-agent"
cd "$work/site"
PATH="$work/bin:$PATH" BUILDKITE_PLUGIN_CPANEL_DEPLOY_TOKEN_SECRET=cpanel-token BUILDKITE_PLUGIN_CPANEL_DEPLOY_TARGET=beta "$hook"
test "$(cat "$work/home/beta/index.html")" = new
echo 'All good.'
