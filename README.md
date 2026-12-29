# hoststat

A small Linux agent, written in [Blood](https://github.com/anomalyco/blood), that reports the machine it runs on as JSON:

```sh
curl http://127.0.0.1:8080/
```

```json
{
  "host": "web01",
  "load": [0.42, 0.38, 0.31],
  "cores": 4,
  "memUsedBytes": 3435973836,
  "memTotalBytes": 16535624089,
  "diskUsedBytes": 51539607552,
  "diskTotalBytes": 107374182400,
  "tempC": 44.2,
  "uptimeSec": 1220400
}
```

- Disk figures are for `/`.
- Used memory is `MemTotal - MemAvailable`.
- `tempC` is `null` on machines without a sensor.

## Run

```sh
blood run
```

| Variable | Default | |
| --- | --- | --- |
| `BIND_ADDR` | `127.0.0.1` | Address to listen on; `0.0.0.0` for every interface |
| `PORT` | `8080` | |

There is no authentication or TLS, so only expose it on a network you trust.

## Deploy

`deploy.sh` installs the agent over SSH on Linux hosts that run systemd and [Tailscale](https://tailscale.com).

```sh
cp deploy.conf.example deploy.conf   # then set your hosts and port
./build.sh                           # static binaries in dist/ for x86-64 and arm64
./deploy.sh                          # every host in deploy.conf, or name some: ./deploy.sh web01
```

Each host runs `~/.local/bin/hoststat` as a systemd user service that listens on its Tailscale address only. Check it with `systemctl --user status hoststat`.

If a host's Tailscale address changes, run `./deploy.sh` for it again.

`build.sh` needs Blood, Clang and LLD. It downloads the musl files it links against from Alpine Linux.

## Develop

```sh
blood test
blood check && blood lint
```

## License

[MIT](LICENSE)
