# Second Flush: a tea shop for learning DevOps

A small shop built as separate services, to be deployed on AWS with full monitoring.

| Service | Job |
|---|---|
| `frontend` | The website, and the only part your browser talks to |
| `products` | Teas and prices |
| `orders` | Checks prices, takes payment, saves the order |
| `payments` | Pretend payments that can be made slow or broken on purpose |
| `db` | PostgreSQL |

## Run it

You only need Docker. The monitoring needs about 2 GB of free memory.

```bash
./start.sh    # prints the shop and Grafana addresses, and the Grafana login
./stop.sh     # stops everything, keeps your orders
./test.sh     # runs the tests (needs Python)
```

## Monitoring

Every service sends its metrics, logs and traces to **Alloy**, which passes them on:

| Tool | Holds |
|---|---|
| Prometheus | Metrics, and the alert rules in `compose/monitoring/alerts.yml` |
| Loki | Logs |
| Tempo | Traces |
| Alertmanager | Sends alerts to Slack, once you run `./connect-slack.sh` |
| Grafana | Shows all of it. The dashboard is `dashboards/shop.json` |

## On AWS

Every push to `main` is tested, built, scanned and stored in ECR by GitHub Actions. The workflow then
saves the new image tag in `helm/shop/values.yaml`, and Argo CD deploys it.

```bash
cd infra/aws && terraform init && terraform apply && cd ../..
# run the "Build and release" workflow on GitHub, then:
git pull && ./cluster-up.sh
./cluster-down.sh    # deletes everything, including the database
```

## Look inside

```bash
docker compose -f compose/compose.yaml ps
docker compose -f compose/compose.yaml logs -f orders payments
docker compose -f compose/compose.yaml exec orders python -c "import urllib.request as u; print(u.urlopen('http://localhost:8000/metrics').read().decode())"
```

## Progress

- [x] Phase 1: app
- [x] Phase 2: monitoring
- [x] Phase 3: AWS with Terraform
- [x] Phase 4: CI/CD
- [ ] Phase 5: monitoring on EKS
- [ ] Phase 6: targets and alerts
- [ ] Phase 7: break it and write it up
