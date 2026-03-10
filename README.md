# Beagle CI

Realtime build/CI daemon for [Beagle](https://github.com/gritzko/librdx) — a decentralized source code management system.

## What it does

Beagle CI watches a Beagle project for code changes and automatically runs build and test commands. Results are displayed in a web dashboard.

### How it works

Two processes run inside a Docker container:

- **be-srv** (port 8800) — Beagle's HTTP server. Reads files from a RocksDB database and serves them over HTTP. When someone does `GET /main.c`, it reconstructs the source text from the stored AST tree.

- **daemon.js** (port 8801) — the CI daemon. Every 3 seconds it:
  1. Fetches the file listing from be-srv
  2. Downloads each file and computes a content hash
  3. Compares hashes with the previous poll
  4. If anything changed — runs the build and test commands from `ci.json`
  5. Saves the result (pass/fail, logs, timing) to `builds.json`
  6. Serves a web dashboard on its own HTTP port

### Developer workflow

```
Developer          Beagle (RocksDB)         CI daemon           Browser
    |                      |                      |                  |
    |-- be post main.c --->|                      |                  |
    |                      |<-- poll GET / --------|                  |
    |                      |--- content changed -->|                  |
    |                      |                       |-- gcc && test   |
    |                      |                       |-- save result   |
    |                      |                       |                  |
    |                      |           GET /index.html -------------->|
    |                      |           GET /builds.json ------------->|
```

## Setup

### Prerequisites

- Docker

### Build and run

```bash
docker build -t beagle .
docker run -it -p 8800:8800 -p 8801:8801 beagle bash
```

The Dockerfile clones librdx from GitHub and builds `be` and `be-srv` automatically.

Inside the container:

```bash
# create a test project
mkdir -p /tmp/testproject
echo 'int main() { return 0; }' > /tmp/testproject/main.c
cat > /tmp/testproject/ci.json << 'EOF'
{"name": "testproject", "build": "gcc-14 -o main main.c", "test": "./main && echo ok"}
EOF

# import into Beagle
cd /tmp/testproject
/src/build/be/be post //testrepo/testproject

# start be-srv
/src/build/be/be-srv 8800 &

# start CI daemon
node /src/ci-app/daemon.js &
```

Open **http://localhost:8801/** in a browser.

## Configuration

Place a `ci.json` in the project root:

```json
{
    "name": "myproject",
    "build": "gcc-14 -o main main.c",
    "test": "./main && echo ok"
}
```

| Field   | Description                        |
|---------|------------------------------------|
| `name`  | Project name shown in the dashboard |
| `build` | Shell command to build the project  |
| `test`  | Shell command to run tests (runs only if build passes) |

### Environment variables

| Variable     | Default | Description              |
|-------------|---------|--------------------------|
| `CI_POLL_MS` | 3000    | Poll interval in ms      |
| `CI_PORT`    | 8801    | Dashboard HTTP port      |
| `BE_BIN`     | /src/build/be/be | Path to `be` binary |

### CLI arguments

```
node daemon.js [be-srv-url] [project-dir]
```

- `be-srv-url` — default `http://127.0.0.1:8800`
- `project-dir` — worktree with `.be` file, default `/tmp/testproject`

## Making changes

To push code changes into Beagle, stop be-srv first (RocksDB allows only one writer):

```bash
pkill be-srv
echo 'int main() { return 1; }' > main.c
/src/build/be/be post main.c
/src/build/be/be-srv 8800 &
```

The CI daemon will detect the changed content on its next poll and trigger a new build.

## Known limitations

- **RocksDB single-writer lock**: `be post` and `be-srv` cannot run simultaneously. The server must be stopped before writing.
- **HTTP POST not implemented in be-srv**: results are served by the daemon's own HTTP server rather than stored back in Beagle.
- **Polling-based**: changes are detected by content hashing every 3 seconds, not by push notifications.

## Project structure

```
beagle/
├── Dockerfile          # Ubuntu 24.04 + gcc-14 + deps
├── README.md
└── ci-app/
    ├── daemon.js       # CI daemon (Node.js)
    └── index.html      # Web dashboard
```
