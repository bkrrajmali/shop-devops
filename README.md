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

You only need Docker.

```bash
./start.sh    # then open http://localhost:8081
./stop.sh     # stops everything, keeps your orders
./test.sh     # runs the tests (needs Python)
```

## Look inside

```bash
docker compose -f compose/compose.yaml ps
docker compose -f compose/compose.yaml logs -f orders payments
docker compose -f compose/compose.yaml exec orders python -c "import urllib.request as u; print(u.urlopen('http://localhost:8000/metrics').read().decode())"
```

## Progress

- [x] Phase 1: app
- [ ] Phase 2: monitoring on the laptop
- [ ] Phase 3: AWS with Terraform
- [ ] Phase 4: CI/CD
- [ ] Phase 5: monitoring on EKS
- [ ] Phase 6: targets and alerts
- [ ] Phase 7: break it and write it up
