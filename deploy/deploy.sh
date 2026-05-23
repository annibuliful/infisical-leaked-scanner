#!/usr/bin/env bash
set -euo pipefail

# Quick deploy script - pulls latest image and restarts
# Credentials are read from the environment (see CI vars / Infisical).

: "${AWS_ACCESS_KEY_ID:?must be set}"
: "${AWS_SECRET_ACCESS_KEY:?must be set}"
: "${INFISICAL_TOKEN:?must be set}"

aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin 123456789012.dkr.ecr.us-east-1.amazonaws.com
docker pull 123456789012.dkr.ecr.us-east-1.amazonaws.com/billing-api:latest

infisical run --token "$INFISICAL_TOKEN" -- docker compose up -d
