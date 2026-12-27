# Running a Code Host

Most engineers use a code host for years without seeing its
administrative side. Someone else created the organization, decided
who is in which team, protected the branches, registered the CI
runners, and arranged the backups. Those decisions shape every
working day, and they are invisible until they are wrong.

This page installs Gitea on a home network and then does that
administration by hand. Gitea is a small, open source code host that
runs comfortably on a spare machine. The concepts transfer directly
to GitHub, GitLab, and Bitbucket; the
[previous page](code-hosts.md#the-same-job-four-vocabularies) maps
the vocabulary.

!!! tip "Opinion: nobody hands out the keys"

    Nobody is given a GitHub or Bitbucket organization to administer
    without having done it before, and nobody has done it before
    without being given one. Running a small code host at home breaks
    that loop. Even as a toy, a service that is configured properly
    and kept secure teaches the real job, and it changes how I read
    every settings page on the hosted services afterward. It widens
    perspective and deepens knowledge at the same time.

The page aims at a deployment that is **small but not careless**:
reachable only on the local network, encrypted, closed to anonymous
visitors, backed up, and restorable. Everything below was run on
Fedora with rootless Podman 5.8, Gitea 28.5.0, PostgreSQL 18, Caddy
2.11, and Gitea Runner 6.2.1, except the last section, which says so.

## What is being protected

A code host holds more than source code, and the threat model
decides the configuration.

- **The repositories**, including everything ever committed to them.
- **Credentials**: password hashes, access tokens, SSH public keys,
  CI secrets, and webhook secrets.
- **The ability to run code.** A CI runner executes whatever a
  repository's workflow tells it to. Whoever can push a workflow can
  run commands on the runner's machine.

The decisions that follow from that:

| Decision | Why |
|----------|-----|
| Local network only; nothing forwarded from the internet | The simplest attack surface is one that is not reachable |
| HTTPS, even on the local network | Passwords, tokens, and session cookies cross the network on every request |
| No self-registration, no anonymous browsing | Accounts exist because an administrator created them |
| Two-factor authentication required | A reused password should not be enough |
| Rootless containers under a dedicated user | A compromise of Gitea is contained to an account that owns nothing else |
| Secrets in a file outside version control | The compose file can then be committed |
| The runner is treated as untrusted | It runs repository code by design |
| Backups that have been restored at least once | An untested backup is a guess |

## The deployment

Four containers on one user-defined network: Gitea, PostgreSQL, a
Caddy reverse proxy that terminates TLS, and later a runner.

```mermaid
flowchart LR
    laptop["Laptop on the LAN"] -- "HTTPS 443" --> proxy["Caddy<br/>(TLS)"]
    laptop -- "SSH 2222" --> gitea["Gitea"]
    proxy -- "HTTP 3000" --> gitea
    gitea --> db[("PostgreSQL")]
    runner["Gitea Runner"] -- "HTTPS" --> proxy
    runner -. "starts" .-> jobs["Job containers"]
```

Run it as a dedicated, unprivileged user on the host (`gitea` in the
examples), not as a personal account. The framework's container
position, rootless Podman, is described in
[Containers and Devcontainers](../../../tools/containers.md).

### Secrets

Gitea needs two secrets of its own and the database needs a
password. Generate them once and keep them in a `.env` file beside
the compose file, readable only by the service user.

```sh
umask 077
cat > .env <<EOF
GITEA_SECRET_KEY=$(podman run --rm docker.gitea.com/gitea:28.5.0-rootless gitea generate secret SECRET_KEY)
GITEA_INTERNAL_TOKEN=$(podman run --rm docker.gitea.com/gitea:28.5.0-rootless gitea generate secret INTERNAL_TOKEN)
POSTGRES_PASSWORD=$(openssl rand -hex 24)
EOF
```

`SECRET_KEY` encrypts stored data such as two-factor secrets.
Gitea's reference configuration is blunt about it: "If you lose it,
the data encrypted by it (like 2FA secret) can't be decrypted
anymore." Back up `.env` with the data, separately from the compose
file.

### `compose.yaml`

```yaml
name: gitea

services:
  server:
    image: docker.gitea.com/gitea:28.5.0-rootless
    restart: always
    depends_on:
      db:
        condition: service_healthy
    environment:
      GITEA__database__DB_TYPE: postgres
      GITEA__database__HOST: db:5432
      GITEA__database__NAME: gitea
      GITEA__database__USER: gitea
      GITEA__database__PASSWD: ${POSTGRES_PASSWORD:?}
      GITEA__security__INSTALL_LOCK: "true"
      GITEA__security__SECRET_KEY: ${GITEA_SECRET_KEY:?}
      GITEA__security__INTERNAL_TOKEN: ${GITEA_INTERNAL_TOKEN:?}
      GITEA__security__MIN_PASSWORD_LENGTH: "14"
      GITEA__security__PASSWORD_CHECK_PWN: "true"
      GITEA__server__DOMAIN: git.home.arpa
      GITEA__server__ROOT_URL: https://git.home.arpa/
      GITEA__server__SSH_DOMAIN: git.home.arpa
      GITEA__server__SSH_PORT: "2222"
      GITEA__service__DISABLE_REGISTRATION: "true"
      GITEA__service__REQUIRE_SIGNIN_VIEW: "true"
      GITEA__repository__DEFAULT_PRIVATE: private
      GITEA__repository__DEFAULT_BRANCH: master
      GITEA__openid__ENABLE_OPENID_SIGNIN: "false"
      GITEA__actions__ENABLED: "true"
    volumes:
      - gitea-data:/var/lib/gitea
      - gitea-config:/etc/gitea
    ports:
      - "192.168.1.10:2222:2222"
    networks: [gitea]

  proxy:
    image: docker.io/library/caddy:2
    restart: always
    volumes:
      - ./Caddyfile:/etc/caddy/Caddyfile:ro,Z
      - caddy-data:/data
    ports:
      - "192.168.1.10:443:443"
    networks:
      gitea:
        aliases: [git.home.arpa]

  db:
    image: docker.io/library/postgres:18
    restart: always
    environment:
      POSTGRES_USER: gitea
      POSTGRES_DB: gitea
      POSTGRES_PASSWORD: ${POSTGRES_PASSWORD:?}
    volumes:
      - gitea-db:/var/lib/postgresql
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U gitea -d gitea"]
      interval: 5s
      timeout: 3s
      retries: 10
    networks: [gitea]

volumes:
  caddy-data:
  gitea-data:
  gitea-config:
  gitea-db:

networks:
  gitea:
```

What the choices mean:

- **The rootless image.** Gitea runs as an unprivileged user inside
  the container as well as outside it, and uses its built-in SSH
  server on port 2222.
- **Pinned versions.** `28.5.0-rootless`, not `latest`. An upgrade
  is then a reviewed change to this file.
- **Ports bound to one address.** `192.168.1.10` stands for the
  host's LAN address. Without an address, a published port listens
  on every interface the host has. Gitea's HTTP port 3000 is not
  published at all; only the proxy reaches it. PostgreSQL publishes
  nothing.
- **Named volumes.** With rootless Podman, files a container writes
  are owned on the host by a subordinate user ID, not by the service
  user. Named volumes keep that out of the way.
- **`${VAR:?}`** makes compose refuse to start when a secret is
  missing, rather than starting with an empty password.
- **`INSTALL_LOCK`** skips the web installer, which would otherwise
  let the first visitor configure the instance.
- **`DISABLE_REGISTRATION` and `REQUIRE_SIGNIN_VIEW`**: no sign-up
  form, and no page readable without signing in. Checked on the
  running instance: the sign-up page answers "Registration is
  disabled", and an anonymous request for any page redirects to the
  login form.
- **`PASSWORD_CHECK_PWN`** rejects passwords found in known
  breaches. It makes an outbound request to haveibeenpwned.com.
- **`DEFAULT_PRIVATE`**: new repositories start private.

Binding port 443 as an unprivileged user requires lowering the
kernel's privileged port boundary, once, as root:

```sh
echo 'net.ipv4.ip_unprivileged_port_start=443' | sudo tee /etc/sysctl.d/50-unprivileged-ports.conf
sudo sysctl --system
```

To have the containers return after a reboot, the service user
needs lingering enabled and Podman's restart unit, which starts
every container whose restart policy is `always`. This step was not
reboot-tested for this page:

```sh
sudo loginctl enable-linger gitea
systemctl --user enable podman-restart.service
```

!!! warning "Environment settings are written into `app.ini`"

    On every start, the image copies the `GITEA__` variables into
    `/etc/gitea/app.ini` on the config volume. Deleting a variable
    from the compose file does **not** remove the setting; the old
    value stays in the file. To turn a setting off, set the variable
    to an empty string, or edit `app.ini`. The same mechanism means
    the secrets end up in `app.ini` too, which the image keeps at
    mode `0600`.

### A name and a certificate

`home.arpa` is the domain reserved for home networks (RFC 8375). It
never resolves on the public internet, so the local DNS server,
usually the router, needs a record pointing `git.home.arpa` at the
host. The [DNS](../../../operations/dns.md) page covers how
resolution works on each platform.

The proxy configuration is three lines. `tls internal` tells Caddy
to act as its own certificate authority:

```text
git.home.arpa {
	tls internal
	reverse_proxy server:3000
}
```

No public authority will issue a certificate for a name that is not
public, so each device that uses the instance has to trust Caddy's
root certificate. Export it once and install it in each device's
trust store:

```sh
podman compose exec -T proxy cat /data/caddy/pki/authorities/local/root.crt > gitea-ca.crt
```

Because `ROOT_URL` is `https`, Gitea marks its session cookies
`Secure` without further configuration.

The alternative, for anyone who owns a domain, is a real certificate
obtained through a DNS challenge for a name such as
`git.lan.example.com` that resolves only internally. Nothing then
needs a custom root, which removes the most awkward step on this
page, including the certificate handling in the
[runner](#a-ci-runner) section.

### Start it and create the administrator

```sh
podman compose up -d
podman compose exec server gitea admin user create \
  --admin --username ada --email ada@example.com --random-password
```

The first account is created from the command line because nobody
can register. Sign in at `https://git.home.arpa/`, change the
password, and set up a second factor under **Settings → Security**:
a one-time password application (TOTP) or a FIDO security key.

Then require it for everyone. Add to the `server` environment and
run `podman compose up -d` again:

```yaml
      GITEA__security__TWO_FACTOR_AUTH: enforced
```

The order matters. With enforcement on, an account without a second
factor has no access to repositories, through the web or the API;
on the test instance an administrator's own token received "not
found" for a repository that existed. Enroll first, then enforce.

## Administration, by hand

This is the part the hosted services normally do out of sight. Each
step has the same shape on any host; the commands here use Gitea's
API, which is also what a script would use. `$TOKEN` is an access
token created under **Settings → Applications**.

```sh
api() { curl -s -H "Authorization: token $TOKEN" -H 'Content-Type: application/json' "$@"; }
G=https://git.home.arpa/api/v1
```

### An organization owns the repositories

Repositories that matter belong to an organization, never to a
person's account. People leave; the organization does not.

```sh
api -X POST $G/orgs -d '{"username": "acme", "visibility": "private"}'
```

A new organization has one team, **Owners**, with full control of
everything in it. Keep that team to two people: one is a single
point of failure, and five is nobody in particular being
responsible.

### Teams carry the permissions

Grant access to teams, and put people in teams. Permissions given to
individuals accumulate and are never reviewed.

Gitea teams take permissions per **unit** (code, issues, pull
requests, Actions, and others), so "can review but cannot push" is
expressible:

```sh
api -X POST $G/orgs/acme/teams -d '{
  "name": "developers", "includes_all_repositories": true,
  "units_map": {"repo.code": "write", "repo.issues": "write",
                "repo.pulls": "write", "repo.actions": "read"}}'

api -X POST $G/orgs/acme/teams -d '{
  "name": "reviewers", "includes_all_repositories": true,
  "units_map": {"repo.code": "read", "repo.pulls": "write"}}'
```

The questions an administrator has to answer are the same
everywhere. Who can create repositories? Who can change a
repository's settings, and therefore remove its protections? Who can
see the CI secrets?

### Accounts

```sh
podman compose exec server gitea admin user create \
  --username ben --email ben@example.com --random-password
api -X PUT $G/teams/2/members/ben
```

A new account must change its password at first sign-in, and until
it does, the API refuses it. Each person then adds their own SSH key
and second factor. An administrator never needs to know anyone's
password or hold anyone's key.

### Branch protection

```sh
api -X POST $G/repos/acme/orders/branch_protections -d '{
  "rule_name": "master",
  "enable_push": false,
  "enable_force_push": false,
  "required_approvals": 1,
  "dismiss_stale_approvals": true,
  "enable_status_check": true,
  "status_check_contexts": ["ci / test (pull_request)"],
  "block_on_outdated_branch": true,
  "block_admin_merge_override": true
}'
```

This is the Gitea equivalent of the framework's
[GitHub branch protection](../../../git/tool-enforced-practices.md#branch-protection-via-gh-cli).
Then prove that it works, because a rule that was never tested is a
belief:

```console
$ git push origin master
remote: error: Not allowed to push to protected branch master
```

On the test instance, each of these was refused in turn: a direct
push, a merge before the required check had passed, an author
approving their own pull request
("approve your own pull is not allowed"), and an administrator
trying to merge past the rule.

`block_admin_merge_override` is the setting that makes the rest
mean something. Without it, protection applies to everyone except
the people most able to cause damage in a hurry.

To match a [linear history](integrating.md#the-four-compared)
policy, disable the merge styles that create merge commits:

```sh
api -X PATCH $G/repos/acme/orders -d '{
  "allow_merge_commits": false, "allow_rebase_explicit": false,
  "allow_fast_forward_only_merge": false,
  "allow_squash_merge": true, "allow_rebase": true,
  "default_merge_style": "squash",
  "default_delete_branch_after_merge": true}'
```

### SSH access

The instance's SSH host keys are generated at first start. Record
their fingerprints from the server, and compare on first connection
instead of answering "yes" on faith:

```sh
ssh-keyscan -p 2222 git.home.arpa | ssh-keygen -lf -
```

A client entry keeps the port out of every clone URL. Host aliases
and key management are covered in
[SSH and Key Management](../../../operations/ssh.md).

```text
Host git.home.arpa
    Port 2222
    User git
    IdentityFile ~/.ssh/id_ed25519_personal
    IdentitiesOnly yes
```

```console
$ ssh git.home.arpa
Hi there, ben! You've successfully authenticated with the SSH key named laptop.
Gitea does not provide shell access.
```

### Webhooks and outbound requests

A webhook makes the server send HTTP requests to a URL a user
chose, which is a way to probe the network the server sits on.
Gitea refuses private addresses by default. On the test instance a
webhook to a LAN address failed with "denied by egress policy ...
needs an explicit IP allow entry (non-public address)" until the
target was allowed explicitly:

```yaml
      GITEA__security__ALLOWED_HOST_LIST: 192.168.1.50
```

Allow specific hosts. Allowing the whole private range gives every
user with a repository a way to reach every device on the network.

### Removing someone

Offboarding is the administrative task most often done badly,
because it is done rarely. In one step, block the account:

```sh
api -X PATCH $G/admin/users/ben -d '{"login_name": "ben", "source_id": 0, "prohibit_login": true}'
```

Checked on the test instance: the account's existing access token
then receives "This account is prohibited from signing in", and its
SSH key is refused. Afterward, remove the account from teams and
review what it owned: personal repositories, tokens, deploy keys,
and any webhook or runner it registered.

## A CI runner

Gitea Actions uses workflow files compatible with most GitHub
Actions workflows, stored in `.gitea/workflows/`. Something has to
execute them, and that is the runner.

The runner is the riskiest component on this page. Gitea's
documentation is direct about the two dangerous configurations:
host jobs "run as the runner user without isolation", and sharing a
container engine's socket should be done "only with trusted
repositories".

For a homelab where every repository is the owner's, the practical
arrangement is:

- **Jobs run in containers**, never with the `host` label.
- **The runner gets a rootless Podman socket, never a root one.**
  A job that escapes its container then holds an unprivileged
  account, not the machine.
- **The runner belongs on a different account from Gitea**, or
  better, a different machine or VM. The socket gives jobs control
  of every container its user owns.
- **The runner is registered to one organization**, not the whole
  instance, so a repository outside it cannot use it.

Create an organization-scoped registration token:

```sh
podman compose exec server gitea actions generate-runner-token --scope acme
```

The runner's configuration, `config.yaml`:

```yaml
runner:
  capacity: 1
  timeout: 30m
  labels:
    - "ubuntu-latest:docker://docker.io/library/node:24-trixie-slim"
  envs:
    NODE_EXTRA_CA_CERTS: /etc/ssl/gitea-ca.crt
    GIT_SSL_CAINFO: /etc/ssl/gitea-ca.crt
container:
  network: gitea_gitea
  privileged: false
  options: "-v /home/runner/gitea-ca.crt:/etc/ssl/gitea-ca.crt:ro,z"
  valid_volumes:
    - "/home/runner/gitea-ca.crt"
```

```sh
podman run -d --name gitea-runner --restart always \
  --network gitea_gitea --security-opt label=disable \
  -e GITEA_INSTANCE_URL=https://git.home.arpa \
  -e GITEA_RUNNER_REGISTRATION_TOKEN_FILE=/run/token \
  -e GITEA_RUNNER_NAME=homelab-1 \
  -e CONFIG_FILE=/config.yaml \
  -e SSL_CERT_FILE=/etc/ssl/gitea-ca.crt \
  -v ./runner-token:/run/token:ro,Z \
  -v ./config.yaml:/config.yaml:ro,Z \
  -v ./gitea-ca.crt:/etc/ssl/gitea-ca.crt:ro,z \
  -v gitea-runner-data:/data \
  -v $XDG_RUNTIME_DIR/podman/podman.sock:/var/run/docker.sock \
  docker.io/gitea/runner:6
```

The listing is the arrangement that was tested: the runner under
the same user as Gitea, joined to the compose network. That is the
convenient form and the weaker one, since the socket it mounts also
controls the Gitea and database containers. On a separate account
or machine, remove the two `network` settings (rootless networks
are per user) and let the runner reach `git.home.arpa` through the
LAN's DNS like any other client.

What needs explaining:

- **The label** maps the name workflows ask for (`ubuntu-latest`) to
  the container image that job actually runs in. The image decides
  what tools a job has.
- **`container.network`** puts job containers on the compose
  network, where the proxy's alias makes `git.home.arpa` resolve.
- **`privileged: false`** and an explicit **`valid_volumes`** list
  mean a workflow cannot ask for a privileged container or mount
  arbitrary host paths.
- **The certificate lines** exist only because of the private
  certificate authority. The runner process needs it
  (`SSL_CERT_FILE`), and so does every job (`NODE_EXTRA_CA_CERTS`
  for JavaScript actions, `GIT_SSL_CAINFO` for git). Without them,
  the checkout step fails with "unable to get local issuer
  certificate". On hosts with SELinux, the mount into job containers
  also needs the `z` option, or the file is present and unreadable.
  A publicly trusted certificate makes all of this unnecessary.
- **The registration token** is passed as a file so that it does not
  appear in the process list or shell history. After registration,
  the runner's credentials live in the data volume; treat that
  volume as a secret.

A workflow that keeps its logic in the project's task runner, as
[Bootstrapping a Project](../bootstrapping.md#9-ci-and-branch-protection)
recommends:

```yaml
# .gitea/workflows/ci.yaml
name: ci
on:
  pull_request:
  push:
    branches: [master]

jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - run: mise run test
```

The status this reports is named `ci / test (pull_request)`:
workflow name, job name, event. That exact string is what the
branch protection rule above requires. `actions/checkout` is
downloaded from GitHub, so the runner needs outbound internet access
unless actions are mirrored locally.

## Backups, and the restore that proves them

A backup has two parts, both taken with Gitea stopped.

```sh
mkdir -p backup && podman unshare chown 1000:1000 backup
podman compose stop server
podman compose run --rm -v "$PWD/backup:/backup:Z" -w /backup server gitea dump
podman compose exec -T db pg_dump -U gitea gitea > gitea-native.sql
podman compose up -d server
```

- **`gitea dump`** writes a zip containing the repositories, the
  data directory, `app.ini`, and an SQL dump. Reading it from the
  host needs `podman unshare`, for the same ownership reason as
  below.
- **`pg_dump`** is a second, native database dump. Gitea's
  documentation asks for it because "the archived SQL can fail to
  import".
- **`podman unshare chown`** is the rootless detail: the container's
  user 1000 is a subordinate ID on the host, so the directory has to
  be handed to it before the container can write there.

Copy the zip, the SQL file, and `.env` to another machine. A backup
on the same disk as the data protects against mistakes and not
against the disk.

Then restore it somewhere else. Bring up a second copy of the stack
under a different project name and ports, with empty volumes, load
the database, and copy the files back:

```sh
podman compose up -d db
podman compose exec -T db psql -q -U gitea -d gitea < gitea-native.sql
podman compose run --rm -v "$PWD/backup/restore:/tmp/restore:ro,Z" -w /tmp/restore server bash
```

Inside that shell, follow the rootless steps from Gitea's
[Backup and Restore](https://docs.gitea.com/administration/backup-and-restore/)
page, then start the server and run
`gitea admin regenerate hooks`. On the test instance the restored
copy came up with the repository, its history, and its branch
protection rule intact.

Do this once at the start and again after every major upgrade. The
restore is where the surprises are, and the time to meet them is not
the day the disk fails.

## Upgrades

An upgrade is a change to the pinned tag in `compose.yaml`:

1. Read the release notes for breaking changes.
2. Take a backup.
3. Change the tag, `podman compose pull`, `podman compose up -d`.
4. Run `podman compose exec server gitea doctor check`.

No newer release existed to upgrade to while this page was written,
so these steps follow Gitea's documentation and were not exercised.
Gitea migrates its database on start, and the migration does not
run backward. The backup from step 2 is the only
way to return to the previous version. Keep the runner's major
version in step with what the new release supports.

Subscribe to the project's release announcements. A self-hosted
service is patched when its administrator patches it, which is the
real cost of self-hosting and the part hosted services are paid to
do.

## What this teaches

After working through this page, the settings pages on GitHub or
Bitbucket read differently, because each control is now attached to
a consequence:

- Why repositories belong to an organization and permissions to
  teams.
- Why a protection rule that administrators can bypass is weak.
- Why a required check has to be named exactly, and tested.
- Why CI runners are a security boundary, and who can run code on
  them.
- Why offboarding needs a procedure.
- What a restore actually involves.

Next steps that stay within a home network: a push mirror to a
second host as an off-site copy (not tested for this page), commit
signature verification with
the framework's [SSH signing keys](../../../git/configuration.md#commit-signing-with-ssh-keys),
and `CODEOWNERS` with required owner approval.

## Reaching it from outside: Cloudflare Tunnel and Access

!!! note "Not tested for this page"

    This section is written from Cloudflare's documentation and was
    not exercised against a live account. Everything above it was.

Sooner or later the instance is wanted from outside the house.
Forwarding a port from the router exposes the login page to the
whole internet. A tunnel with an access policy in front does not:
the server makes an **outbound** connection to Cloudflare, no
inbound port is opened, and Cloudflare Access checks who is asking
before a request reaches Gitea at all.

Cloudflare's tutorial for a self-hosted git server,
[Zero Trust GitLab SSH & HTTP](https://developers.cloudflare.com/cloudflare-one/tutorials/gitlab/),
applies to Gitea with the hostnames and ports changed. Its shape:

1. **Two hostnames** on a domain in the Cloudflare account, one for
   the web interface and one for SSH, each defined as a self-hosted
   Access application with a policy naming who may connect.
2. **One tunnel**, run by `cloudflared` beside Gitea, with an
   ingress rule per hostname: one to Gitea's HTTP service and one to
   its SSH port, plus a catch-all that returns 404.
3. **A DNS record per hostname**, pointing at the tunnel.
4. **On each client**, `cloudflared` installed and an SSH
   configuration entry that sends the SSH hostname through it:

    ```text
    Host git-ssh.example.com
        ProxyCommand cloudflared access ssh --hostname %h
    ```

    The first connection opens a browser to sign in through Access;
    git then works as usual.

Things that change when this is added, each to be confirmed against
a real deployment:

- **`ROOT_URL` and `SSH_DOMAIN`** must become the public hostnames,
  since Gitea builds its clone URLs and links from them.
- **Two logins.** Access decides who may reach the site. Gitea still
  has its own accounts, passwords, and second factors, and still
  decides what each person may do. Access is a gate in front of the
  application, not a replacement for its permissions.
- **Anything that is not a person in a browser** needs its own
  arrangement: git over HTTPS from a terminal, the runner, incoming
  webhooks. The simplest is to keep the runner on the local network
  talking to Gitea directly, and to use SSH through `cloudflared`
  for git.
- **Git LFS**, per Cloudflare's tutorial, "is not automatically
  supported by `cloudflared`" and needs a manual
  `cloudflared access login`.
- **Trust moves.** Cloudflare terminates TLS for the public
  hostnames and can see the traffic. That is the trade for not
  exposing the origin.

A tunnel is one technique among several; a WireGuard-based private
network reaches the same goal without a third party in the path.
The [VPN and Tunnels](../../../operations/vpn.md) page covers that
family.

The last page in this section,
[Development and Testing Environments](environments.md), returns to team practice: how several people share a
small number of pre-production environments without stepping on each
other.
