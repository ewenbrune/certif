#!/usr/bin/env bash
# Builds a two-tier local PKI: Root CA -> Intermediate CA.
# All material is written under .runtime/ca/ (git-ignored).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CA="${ROOT}/.runtime/ca"

mkdir -p \
  "$CA/root/newcerts" "$CA/root/private" "$CA/root/certs" "$CA/root/crl" \
  "$CA/intermediate/newcerts" "$CA/intermediate/private" \
  "$CA/intermediate/certs" "$CA/intermediate/crl" "$CA/intermediate/csr"
touch "$CA/root/index.txt" "$CA/intermediate/index.txt"
[ -f "$CA/root/serial" ]         || echo 1000 > "$CA/root/serial"
[ -f "$CA/root/crlnumber" ]      || echo 1000 > "$CA/root/crlnumber"
[ -f "$CA/intermediate/serial" ] || echo 1000 > "$CA/intermediate/serial"
[ -f "$CA/intermediate/crlnumber" ] || echo 1000 > "$CA/intermediate/crlnumber"

# ------------------------------------------------ root CA config
cat > "$CA/root.cnf" <<EOF
[ ca ]
default_ca = CA_default

[ CA_default ]
dir            = $CA/root
database       = \$dir/index.txt
new_certs_dir  = \$dir/newcerts
certificate    = \$dir/certs/ca.cert.pem
private_key    = \$dir/private/ca.key.pem
serial         = \$dir/serial
crlnumber      = \$dir/crlnumber
default_md     = sha256
default_days   = 1825
policy         = policy_loose
email_in_dn    = no
unique_subject = no

[ policy_loose ]
countryName             = optional
stateOrProvinceName     = optional
organizationName        = optional
organizationalUnitName  = optional
commonName              = supplied
emailAddress            = optional

[ v3_intermediate_ca ]
basicConstraints       = critical, CA:true, pathlen:0
keyUsage               = critical, digitalSignature, keyCertSign, cRLSign
subjectKeyIdentifier   = hash
authorityKeyIdentifier = keyid:always,issuer
EOF

# ----------------------------------------- intermediate CA config
cat > "$CA/intermediate.cnf" <<EOF
[ ca ]
default_ca = CA_default

[ CA_default ]
dir            = $CA/intermediate
database       = \$dir/index.txt
new_certs_dir  = \$dir/newcerts
certificate    = \$dir/certs/intermediate.cert.pem
private_key    = \$dir/private/intermediate.key.pem
serial         = \$dir/serial
crlnumber      = \$dir/crlnumber
default_md     = sha256
default_days   = 825
policy         = policy_loose
email_in_dn    = no
unique_subject = no

[ policy_loose ]
countryName             = optional
stateOrProvinceName     = optional
organizationName        = optional
organizationalUnitName  = optional
commonName              = supplied
emailAddress            = optional

[ v3_leaf ]
basicConstraints       = critical, CA:false
keyUsage               = critical, digitalSignature, keyEncipherment
extendedKeyUsage       = serverAuth, clientAuth
subjectKeyIdentifier   = hash
authorityKeyIdentifier = keyid:always,issuer
EOF

# ------------------------------------------------ root CA key + cert
if [[ ! -f "$CA/root/private/ca.key.pem" ]]; then
  echo "[..] generating Root CA key + self-signed certificate"
  openssl genrsa -out "$CA/root/private/ca.key.pem" 2048
  openssl req -x509 -new -nodes -key "$CA/root/private/ca.key.pem" \
    -sha256 -days 3650 -out "$CA/root/certs/ca.cert.pem" \
    -subj "/C=FR/O=TLS Lab/CN=TLS Lab Root CA"
fi

# ----------------------------------------- intermediate key + cert
if [[ ! -f "$CA/intermediate/private/intermediate.key.pem" ]]; then
  echo "[..] generating Intermediate CA key + certificate (signed by Root)"
  openssl genrsa -out "$CA/intermediate/private/intermediate.key.pem" 2048
  openssl req -new -key "$CA/intermediate/private/intermediate.key.pem" \
    -out "$CA/intermediate/csr/intermediate.csr.pem" \
    -subj "/C=FR/O=TLS Lab/CN=TLS Lab Intermediate CA"
  openssl ca -batch -config "$CA/root.cnf" \
    -extensions v3_intermediate_ca -days 1825 -notext \
    -in "$CA/intermediate/csr/intermediate.csr.pem" \
    -out "$CA/intermediate/certs/intermediate.cert.pem"
fi

# --------------------------------------------- chain + trust bundles
cat "$CA/intermediate/certs/intermediate.cert.pem" \
    "$CA/root/certs/ca.cert.pem" > "$CA/intermediate/certs/ca-chain.pem"
cat "$CA/root/certs/ca.cert.pem" \
    "$CA/intermediate/certs/intermediate.cert.pem" > "$CA/trust.pem"

echo "[ok] PKI ready under ${CA}"
echo "  root CA      : ${CA}/root/certs/ca.cert.pem"
echo "  intermediate : ${CA}/intermediate/certs/intermediate.cert.pem"
echo "  trust bundle : ${CA}/trust.pem  (root + intermediate, for clients)"
echo "  server chain : ${CA}/intermediate/certs/ca-chain.pem (for nginx)"
