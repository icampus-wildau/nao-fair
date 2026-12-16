# nao-fair

*Install and start the operator app for one NAO at a university fair.*

![Python](https://img.shields.io/badge/python-3.12-blue?style=flat-square)
![Node](https://img.shields.io/badge/node-22.12%2B-blue?style=flat-square)
![License: Apache 2.0](https://img.shields.io/badge/license-Apache%20License%202.0-blue)

This repository pins [nao-fair-server](https://github.com/icampus-wildau/nao-fair-server) and [nao-fair-frontend](https://github.com/icampus-wildau/nao-fair-frontend) and supplies the install and start commands. The server embeds the conversation engine [Zuruf](https://github.com/vschroeter/Zuruf); one FastAPI process serves the UI, the API and the conversation. No Zuruf checkout is needed next to this one.

Use it to run the booth app, or to edit prompts, knowledge, and sensor mappings before a robot is connected. An API-only server setup stays in the [server README](https://github.com/icampus-wildau/nao-fair-server#setup).

## Requirements

Linux x86-64. The server supports Python 3.12 only, and the locked `qi` wheel of the robot extra has no Windows or Linux ARM build.

- Git and [uv](https://docs.astral.sh/uv/getting-started/installation/). uv uses a Python 3.12 from `PATH` or installs its own.
- Read access to [github.com/vschroeter/Zuruf](https://github.com/vschroeter/Zuruf) while it is private: uv fetches the server's Zuruf dependency from Git at the locked commit. With the GitHub CLI: `gh auth login`, then `gh auth setup-git`.
- Node.js 22.12+, with [pnpm](https://pnpm.io/installation). The frontend's `zuruf-client` is a tarball in `nao-fair-frontend/vendor/` and needs no access.
- Docker Engine with the Compose plugin and BuildKit, only for the production container

A robot and cloud keys are not required to edit configuration. For a real conversation, set the Gladia and OpenAI keys, reach the NAO on TCP 9559 or 9561 and 8765, and install the [robot microphone bridge](https://github.com/icampus-wildau/nao-websocket-bridge#install-from-a-laptop).

## Install and start

```bash
git clone --recurse-submodules https://github.com/icampus-wildau/nao-fair.git
cd nao-fair
git submodule update --init   # only if the clone omitted submodules
./install.sh                  # locked installs: server with robot extra, frontend deps; does not build or start
./start-nao-fair.sh           # builds the UI, serves http://127.0.0.1:8000
```

`./install.sh` runs `uv sync --locked --extra dev --extra robot` in the server and `pnpm install --frozen-lockfile` in the frontend; neither changes a lockfile. Ctrl+C stops the server. Restart after backend changes, and free port 8000 first.

Development, with frontend reload at [http://127.0.0.1:5173](http://127.0.0.1:5173) and the API still on port 8000:

```bash
./start-nao-fair-dev.sh   # Ctrl+C stops both; backend changes still need a restart
```

OpenAI and Gladia keys are set in the app under **System → Schlüssel**, or with `OPENAI_API_KEY` and `GLADIA_API_KEY`. `NAO_BRIDGE_TOKEN` is the microphone-bridge path token. `NAO_FAIR_PORT` changes the port.

## Production container

```bash
./start-nao-fair-docker.sh   # linux/amd64, host network, foreground; Ctrl+C stops it
```

Open [http://127.0.0.1:8000](http://127.0.0.1:8000). The script refuses a checkout whose submodules are not at the recorded commits, builds the image `nao-fair:local` and starts it with Compose. The build needs Docker's network access to GitHub and PyPI and a GitHub token that can read Zuruf: `GITHUB_TOKEN`, or the GitHub CLI's login. The token reaches the build as a BuildKit secret and is not stored in the image.

The image contains the built frontend and the server installed from its wheel with the robot extra (including the packaged base project `zuruf.toml`); no Git, uv or source checkout. It runs as an unprivileged user. Operator data is kept out of the image: the database, operator keys and accepted robot host keys live in the volume at `/data`. Compose mounts `nao-fair-server/data` there and runs the container as the current user, so the container and `./start-nao-fair.sh` share the database and operator secrets. `NAO_FAIR_PORT` and `NAO_FAIR_IMAGE` change the port and the image name.

Without Compose, the same image with a named volume:

```bash
GITHUB_TOKEN="$(gh auth token)" docker build --secret id=github_token,env=GITHUB_TOKEN -t nao-fair:local .
docker volume create nao-fair-data
docker run --rm --init --network host -v nao-fair-data:/data nao-fair:local
```

On Docker Desktop, use Linux containers and enable **Settings → Resources → Network → Enable host networking**.

### Network

The container uses the host network and listens on 127.0.0.1 only; nothing is published on the fair network.

- **NAO:** the server dials the robot: NAOqi on TCP 9559 or 9561, the microphone bridge on TCP 8765. The robot needs no connection back.
- **Browser test (WebRTC):** the page's signalling runs over HTTP on the app's port; the audio runs over UDP between the browser and the server on a new port per call, chosen anew each time (no fixed range, no STUN or TURN). A firewall on the PC must let the server's Python receive UDP from the browser's network. Bridge networking with published ports is not supported: the call would offer the container's addresses.

## Windows

Native Windows cannot install the robot extra. For the scripts above, use WSL 2 and open [http://127.0.0.1:8000](http://127.0.0.1:8000) in a Windows browser.

To edit the server in a dev container, open `nao-fair-server` and choose **Dev Containers: Reopen in Container**. The frontend still runs on the host: `./start-nao-fair-dev.sh` from this repository, or `pnpm run dev` in `nao-fair-frontend`. The container uses the host network, so the host dev server reaches the API on port 8000.

## Without a robot

Prompts, knowledge, pronunciation, vocabulary, sensor mappings, dialogs, and scenarios can be edited and saved while no robot is connected. Loading a scenario fills the draft; **Lokal speichern** applies configuration on the server. With a robot connected, **Speichern und übertragen** also sends it to the robot. Hardware actions stay unavailable.

**System → Tests** runs the conversation with the browser microphone. With no robot connected, **Gespräch ohne NAO testen** on the dashboard opens that screen. The microphone starts only from **Mikrofontest starten**. Requirements are in the server README, [Test the conversation without a NAO](https://github.com/icampus-wildau/nao-fair-server#test-the-conversation-without-a-nao).

### Microphone and media limits

- **Secure context.** Browsers give a page the microphone only on `https://` or `http://localhost`. Open the app as `http://127.0.0.1:8000` or `http://localhost:8000` on the PC that runs it. `http://<LAN address>:8000` gets no microphone, and the server binds only 127.0.0.1 anyway.
- **Who may start it.** The test admits only requests to `localhost` or an IP address from pages of this machine; a hostname such as an HTTPS tunnel's name is refused. Only one test runs at a time, and only while no robot is connected.
- **Timeouts.** The page's secret lasts 60 s and is renewed for every reconnect. Setup may take up to 60 s. Zuruf ends a WebRTC call that has no connection or no audio within 15 s, or no audio for 3 s once it ran; the page reconnects up to three times, a second apart. The server ends the test after 60 s without a browser call, and when the window closes, the operator stops it, or Apply changes the robot or the language.

### Optional remote testing

To test from a laptop other than the server PC, forward the port over SSH so that the page stays on localhost: `ssh -L 8000:127.0.0.1:8000 <server-pc>`, then open `http://localhost:8000` on the laptop. Only the page's TCP traffic goes through the tunnel; the audio still flows over UDP between the laptop and the server PC, so both must be in the same LAN or VPN. Android Chrome over USB works the same way with `adb reverse tcp:8000 tcp:8000` and Wi-Fi in the same network. Neither has been tested with this app; a public network or a TURN relay is not supported.

## Checks

From `nao-fair-frontend`:

```bash
pnpm test
pnpm run typecheck
pnpm run test:e2e   # production client, API on 8001, preview on 4183, Zuruf on 8002; all must be free
```

The test server uses a temporary directory and does not read operator data. Browser choice and the Python path are in the [frontend README](https://github.com/icampus-wildau/nao-fair-frontend).

## Move a pinned checkout

The server and frontend stay on the commits recorded here. Pulling this repository does not move either checkout to that day's `main`.

```bash
git -C nao-fair-server fetch origin
git -C nao-fair-server checkout origin/main
# same two commands with nao-fair-frontend
```

Review the pair, then commit the new submodule pointers.

## Decisions

Domain language, runtime rules, and server decisions are in the server's
[glossary](nao-fair-server/GLOSSARY.md), [behavior reference](nao-fair-server/docs/behavior.md),
and [ADR index](nao-fair-server/docs/adr/README.md). The
[frontend requirements](nao-fair-frontend/requirements.md) describe the current UI.

- [Pin the server and frontend as submodules](docs/adr/0001-pin-server-and-frontend.md)
- [Run production Docker on the host network](docs/adr/0002-production-docker-host-network.md)
