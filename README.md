# cPanel Deploy Buildkite Plugin

[![Tests](https://github.com/arabyhost/cpanel-deploy-buildkite-plugin/actions/workflows/tests.yml/badge.svg)](https://github.com/arabyhost/cpanel-deploy-buildkite-plugin/actions/workflows/tests.yml)

Deploys what a step built to any cPanel hosting account, with an API token. No SSH, no FTP, nothing to install on the server.

Shared hosting plans often come without SSH, so the usual `rsync` has nothing to connect to. cPanel's API is there on every plan that has API tokens. After your command succeeds, the plugin packs the folder, uploads it in one request, unpacks it over `public_html` and removes the archive.

## Example

```yaml
steps:
  - label: Build and deploy
    command: npm ci && npm run build
    branches: main
    concurrency: 1
    concurrency_group: website/deploy
    plugins:
      - arabyhost/cpanel-deploy#v1.0.0:
          host: server.example.com
          username: demo
          source: dist
```

With the token in a Buildkite secret, another folder on the server, and files to leave out:

```yaml
steps:
  - label: Deploy the beta
    command: npm ci && npm run build
    plugins:
      - arabyhost/cpanel-deploy#v1.0.0:
          host: server.example.com
          username: demo
          token-secret: cpanel-token
          source: dist
          target: beta.example.com
          exclude:
            - "*.map"
            - drafts/
```

## The token

1. In cPanel open **Security › Manage API Tokens**, choose **Create** and copy the token. cPanel shows it once.
2. Set it as `CPANEL_TOKEN` in the agent's `environment` hook, or keep it as a [Buildkite secret](https://buildkite.com/docs/pipelines/security/secrets/buildkite-secrets) and name that secret in `token-secret`. Never write it in the pipeline itself.

The token can do all that the account can. Make one for each pipeline, so you can revoke it alone. If the menu is missing, your hosting company has switched API tokens off. [ArabyHost](https://arabyhost.com/en/) has them on in its website plans.

## Configuration

### `host` (required, string)

The server's own name, the one in the address of your cPanel. The port is 2083, or write `name:port`. Do not use a domain that sits behind Cloudflare or another proxy.

### `username` (required, string)

The cPanel username.

### `source` (optional, string)

The folder to deploy, such as `dist` or `build`. The default is the whole checkout, without `.git` and `.env`.

### `target` (optional, string)

The folder that receives it, inside the account's home. The default is `public_html`.

### `exclude` (optional, string or array)

Names or paths to leave out, such as `*.map` or `docs/`.

### `token-env` (optional, string)

The environment variable that holds the API token. The default is `CPANEL_TOKEN`.

### `token-secret` (optional, string)

The name of a Buildkite secret that holds the API token. It is used in place of `token-env`.

### `image` (optional, string)

The image that does the work, for teams that keep their own copy. The default is `ghcr.io/arabyhost/cpanel-deploy:1`.

## Good to know

- **Nothing is deleted.** Files that the server has and the build lacks stay there. Uploads and `.htaccess` survive, and so do old assets.
- **It is not atomic.** Files are replaced one after the other, so a visitor can meet a mix of old and new for a moment.
- **It runs no commands on the server.** For `composer install` or a migration you need SSH or cPanel's Git Version Control. The guide to [automatic deploys from GitHub to cPanel hosting](https://arabyhost.com/en/guides/deploy-from-github/) compares the ways.
- **A failed command deploys nothing**, and a failed deploy fails the step.
- The agent needs `bash` and `docker`.

The same tool runs as a [GitHub action, a Woodpecker or Drone plugin and a GitLab CI job](https://github.com/arabyhost/cpanel-deploy).

## Developing

`tests/run.sh` runs the hook with the published image against a stand-in for cPanel, which comes from a checkout of [arabyhost/cpanel-deploy](https://github.com/arabyhost/cpanel-deploy).

## License

MIT, see [LICENSE](LICENSE). Made by [ArabyHost](https://arabyhost.com/en/), web hosting and domains for Egypt and the Arab world. This is not a product of cPanel, L.L.C.
