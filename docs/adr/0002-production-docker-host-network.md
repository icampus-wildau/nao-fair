# Run production Docker on the host network

The production image is one linux/amd64 container: the server installed from its wheel with the robot extra and Zuruf's WebRTC extra, plus the built frontend. It joins the host network and listens on 127.0.0.1:8000. The operator UI has no login, so a published port would expose it on the fair network. Host networking also lets the process dial the robot (NAOqi on 9559 or 9561, the microphone bridge on 8765) and lets a browser's WebRTC call reach it: the server offers its host addresses as ICE candidates and takes the media over UDP on a new port per call, which a published port range cannot cover.

Operator data (database, operator secrets, accepted robot host keys) lives only in the volume mounted at `/data`. `compose.yaml` mounts the server's `data/` directory there, so the container and `./start-nao-fair.sh` share it. No data, `.env` file or key is part of the build context or an image layer. While the Zuruf repository is private, the build reads a GitHub token from a BuildKit secret that no layer keeps.

## Considered options

- Bridge networking with port 8000 published. That would bind the UI on the machine's network interfaces, and the WebRTC media would need the container's addresses or a fixed UDP range.
- Reusing the server dev container. That image is an editor environment and does not build the frontend.
- An editable install of the server checkout in the image. The wheel proves that the packaged base project ships with the server, and the image needs neither the sources nor Git at run time.
