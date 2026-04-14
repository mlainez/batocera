#!/bin/sh
#
# Generate test certificates for RAUC bundle signing on the FP2 board.
# DO NOT USE IN PRODUCTION - replace with proper certificates.
#
# This generates:
#   - ca.key.pem  (CA private key - for signing bundles, NOT deployed)
#   - ca.cert.pem (CA certificate - deployed to /etc/rauc/ on device)
#

set -e

BOARD_DIR="$(dirname "$0")/.."
CERT_DIR="${BOARD_DIR}/fsoverlay/etc/rauc"
KEY_DIR="${BOARD_DIR}/scripts"

mkdir -p "${CERT_DIR}" "${KEY_DIR}"

if [ -f "${CERT_DIR}/ca.cert.pem" ]; then
    echo "RAUC CA certificate already exists at ${CERT_DIR}/ca.cert.pem"
    echo "Delete it first if you want to regenerate."
    exit 0
fi

echo "Generating RAUC test CA certificate..."

openssl req -x509 -newkey rsa:4096 -nodes \
    -keyout "${KEY_DIR}/ca.key.pem" \
    -out "${CERT_DIR}/ca.cert.pem" \
    -subj "/O=Batocera-FP2/CN=Batocera FP2 RAUC Test CA" \
    -days 3650

echo ""
echo "Generated:"
echo "  CA cert: ${CERT_DIR}/ca.cert.pem (deployed to device)"
echo "  CA key:  ${KEY_DIR}/ca.key.pem   (for signing bundles only, NOT deployed)"
echo ""
echo "WARNING: These are test certificates only!"
echo "Replace with proper certificates for production use."
echo ""
echo "NOTE: ca.key.pem should NOT be committed to version control."
echo "      Add it to .gitignore for production setups."
