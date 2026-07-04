# MinIO Docker Compose

Production-oriented Docker Compose stack for a distributed MinIO deployment.

The stack runs four MinIO nodes with two data volumes per node, plus an Nginx load balancer for the S3 API and MinIO Console.

## Architecture

- `minio1` through `minio4`: distributed MinIO servers using one erasure-coded pool.
- `nginx`: load balances S3 traffic on port `9000` and Console traffic on port `9001`.
- `mc`: optional MinIO Client container used by the test scripts.
- Docker named volumes: persistent data for each MinIO node and disk path.

## Quick Start

Clone the repository and run one command:

```bash
make up
```

`make up` creates `.env` from `.env.example` when needed, generates root credentials if they are blank, and starts MinIO. It does not create application buckets by default.

To start MinIO and create the GitLab/runner buckets:

```bash
make up-buckets
```

S3 API: `http://localhost:9000`

Console: `http://localhost:9001`

## Configuration

The bootstrap step keeps `.env` local and ignored by git. Blank root credentials are generated on first run, and existing non-empty values are preserved. You can edit `.env` before or after the first run to customize:

- `MINIO_ROOT_USER`
- `MINIO_ROOT_PASSWORD`
- `MINIO_SERVER_URL`
- `MINIO_BROWSER_REDIRECT_URL`
- `S3_PORT`
- `CONSOLE_PORT`

The committed `.env.example` pins image tags. For production, promote only versions you have tested, or replace tags with immutable digests.

## Provisioned Buckets

Bucket provisioning is optional and idempotent:

```bash
make provision-buckets
```

`make up-buckets` is a convenience target that runs startup plus bucket provisioning. `make up BUCKETS=1` is also supported. Plain `make up` always starts MinIO without creating buckets.

Bucket names are intentionally kept out of `.env`. To add or remove buckets, edit the list in `scripts/provision-buckets.sh`.

The optional bucket provisioner creates:

- `gitlab-artifacts`
- `gitlab-lfs`
- `gitlab-uploads`
- `gitlab-packages`
- `gitlab-dependency-proxy`
- `gitlab-terraform-state`
- `gitlab-ci-secure-files`
- `gitlab-pages`
- `gitlab-external-diffs`
- `gitlab-registry`
- `runner-cache`

## Operations

```bash
make bootstrap-env      # create or repair local .env
make config   # validate rendered Compose configuration
make up       # bootstrap and start MinIO only
make up-buckets  # bootstrap, start, and create buckets
make provision-buckets  # create required buckets idempotently
make ps       # show service status
make logs     # follow recent logs
make smoke    # test the running stack
make smoke-buckets  # provision buckets and test the running stack
make down     # stop containers, keep data volumes
make destroy  # stop containers and remove data volumes
make cleanup  # alias for destroy
make clean    # alias for destroy
make distory  # typo-friendly alias for destroy
```

`make destroy`, `make cleanup`, `make clean`, and `make distory` remove Docker volumes and permanently delete MinIO data for this Compose project.

## Tests

Run an isolated end-to-end test on alternate ports:

```bash
make test
```

Run an isolated test that also provisions the GitLab/runner buckets:

```bash
make test-buckets
```

Run a smoke test against the currently running stack:

```bash
make smoke
```

Smoke and e2e tests create a temporary bucket, upload an object, read it back, verify the payload, and clean up the test bucket.

## Production Checklist

- Store `.env` securely and never commit it.
- Use long random root credentials and create app-specific access keys for workloads.
- Terminate TLS at your edge load balancer or add certificates to Nginx, then use HTTPS URLs in `.env`.
- Put each MinIO node and data path on independent disks or hosts. Multiple named volumes on one machine validate the deployment shape but do not provide host-level fault tolerance.
- Monitor `/minio/health/live`, `/minio/health/ready`, container health, disk usage, and MinIO audit logs.
- Back up configuration and test restore, node loss, and disk loss before serving production traffic.
