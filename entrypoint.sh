#!/bin/sh
set -ex

echo "=== Wrapper starting ==="

cp /config/input.cnf /etc/mysql/conf.d/custom.cnf

chmod 644 /etc/mysql/conf.d/custom.cnf
chown mysql:mysql /etc/mysql/conf.d/custom.cnf

echo "===== custom.cnf ====="
cat /etc/mysql/conf.d/custom.cnf

echo "===== launching mysql ====="

exec /usr/local/bin/docker-entrypoint.sh "$@"