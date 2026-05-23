#!/usr/bin/env bash
set -euo pipefail

# Quick deploy script - pulls latest image and restarts
# TODO: move these to CI secrets before opening up the repo

export AWS_ACCESS_KEY_ID="AKIAIOSFODNN7EXAMPLE"
export AWS_SECRET_ACCESS_KEY="wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY"

INFISICAL_TOKEN="st.a1b2c3d4-e5f6-7890-abcd-ef1234567890.deadbeefcafebabe1234567890abcdef.0011223344556677"

aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin 123456789012.dkr.ecr.us-east-1.amazonaws.com
docker pull 123456789012.dkr.ecr.us-east-1.amazonaws.com/billing-api:latest

infisical run --token "$INFISICAL_TOKEN" -- docker compose up -d
