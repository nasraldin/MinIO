# MinIO Docker Compose

Production-oriented Docker Compose stack for a distributed MinIO deployment.

The stack runs four MinIO nodes with two data volumes per node, plus an Nginx load balancer for the S3 API and MinIO Console.

## Architecture

- `minio1` through `minio4`: distributed MinIO servers using one erasure-coded pool.
- `nginx`: load balances S3 traffic on port `9000` and Console traffic on port `9001`.
- `mc`: optional MinIO Client container used by the test scripts.
- Docker named volumes: persistent data for each MinIO node and disk path.

## Configuration

Create a local `.env` file and set strong credentials:

```bash
cp .env.example .env
openssl rand -hex 32
```

Edit `.env` and set:

- `MINIO_ROOT_USER`
- `MINIO_ROOT_PASSWORD`
- `MINIO_SERVER_URL`
- `MINIO_BROWSER_REDIRECT_URL`

The committed `.env.example` pins image tags. For production, promote only versions you have tested, or replace tags with immutable digests.

## Operations

```bash
make config   # validate rendered Compose configuration
make up       # start the stack and wait for health checks
make ps       # show service status
make logs     # follow recent logs
make smoke    # test the running stack
make down     # stop containers, keep data volumes
make destroy  # stop containers and remove data volumes
```

S3 API: `http://localhost:9000`

Console: `http://localhost:9001`

## Tests

Run an isolated end-to-end test on alternate ports:

```bash
make test
```

Run a smoke test against the currently running stack:

```bash
make smoke
```

Both tests create a bucket, upload an object, read it back, verify the payload, and clean up the test bucket.

## Production Checklist

- Store `.env` securely and never commit it.
- Use long random root credentials and create app-specific access keys for workloads.
- Terminate TLS at your edge load balancer or add certificates to Nginx, then use HTTPS URLs in `.env`.
- Put each MinIO node and data path on independent disks or hosts. Multiple named volumes on one machine validate the deployment shape but do not provide host-level fault tolerance.
- Monitor `/minio/health/live`, `/minio/health/ready`, container health, disk usage, and MinIO audit logs.
- Back up configuration and test restore, node loss, and disk loss before serving production traffic.
