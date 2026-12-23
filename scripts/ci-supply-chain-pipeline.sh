#!/usr/bin/env bash
# OmniPay Zero-Trust - P4 Supply Chain
# Docker + Trivy + Syft + Harbor + Cosign

set -Eeuo pipefail

SERVICE_NAME="${1:-transaction}"
IMAGE_TAG="${2:-$(git rev-parse --short HEAD 2>/dev/null || echo latest)}"

HARBOR_REGISTRY="${HARBOR_REGISTRY:-harbor.omnipay.local:30002}"
HARBOR_PROJECT="${HARBOR_PROJECT:-omnipay}"

IMAGE="${HARBOR_REGISTRY}/${HARBOR_PROJECT}/${SERVICE_NAME}-service:${IMAGE_TAG}"
BUILD_DIR="services/${SERVICE_NAME}"
SBOM_FILE="sbom-${SERVICE_NAME}-${IMAGE_TAG}.spdx.json"

COSIGN_KEY_PATH="${COSIGN_KEY_PATH:-/secrets/cosign.key}"
COSIGN_PUB_PATH="${COSIGN_PUB_PATH:-/secrets/cosign.pub}"

echo "=================================================="
echo "[P4] OmniPay Supply Chain"
echo "Service : ${SERVICE_NAME}"
echo "Image   : ${IMAGE}"
echo "=================================================="

[[ "${SERVICE_NAME}" =~ ^[a-zA-Z0-9_-]+$ ]] || {
    echo "[ERROR] Invalid service name."
    exit 1
}

[[ "${IMAGE_TAG}" =~ ^[a-zA-Z0-9_.-]+$ ]] || {
    echo "[ERROR] Invalid image tag."
    exit 1
}

for tool in docker syft trivy cosign; do
    command -v "${tool}" >/dev/null 2>&1 || {
        echo "[ERROR] Required tool is missing: ${tool}"
        exit 1
    }
done

[[ -f "${BUILD_DIR}/Dockerfile" ]] || {
    echo "[ERROR] Dockerfile not found: ${BUILD_DIR}/Dockerfile"
    exit 1
}

[[ -f "${COSIGN_KEY_PATH}" && -f "${COSIGN_PUB_PATH}" ]] || {
    echo "[ERROR] Cosign key pair not found."
    exit 1
}

: "${COSIGN_PASSWORD:?COSIGN_PASSWORD must be provided by Jenkins Credentials}"
: "${HARBOR_USERNAME:?HARBOR_USERNAME must be provided by Jenkins Credentials}"
: "${HARBOR_PASSWORD:?HARBOR_PASSWORD must be provided by Jenkins Credentials}"

echo "--> Building Docker image..."
docker build -t "${IMAGE}" "${BUILD_DIR}"

echo "--> Scanning image with Trivy..."
trivy image --exit-code 1 --severity HIGH,CRITICAL "${IMAGE}"

echo "--> Generating SPDX SBOM with Syft..."
syft "${IMAGE}" -o "spdx-json=${SBOM_FILE}"

[[ -s "${SBOM_FILE}" ]] || {
    echo "[ERROR] SBOM is empty or was not generated."
    exit 1
}

echo "--> Logging in to Harbor..."
printf '%s' "${HARBOR_PASSWORD}" |
    docker login "${HARBOR_REGISTRY}" \
        --username "${HARBOR_USERNAME}" \
        --password-stdin

echo "--> Pushing image to Harbor..."
docker push "${IMAGE}"

echo "--> Attaching SBOM..."
cosign attach sbom --sbom "${SBOM_FILE}" "${IMAGE}"

echo "--> Signing image with Cosign..."
cosign sign --key "${COSIGN_KEY_PATH}" --yes "${IMAGE}"

echo "--> Verifying Cosign signature..."
cosign verify --key "${COSIGN_PUB_PATH}" "${IMAGE}"

echo "=================================================="
echo "SUCCESS: Image signed and verified."
echo "=================================================="
