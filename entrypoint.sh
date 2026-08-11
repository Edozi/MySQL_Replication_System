#!/bin/sh

set -ex

echo "=== Wrapper starting ==="

## Copy custom MySQL configuration ##
echo "=== Loading custom MySQL configuration ==="
cp /config/input.cnf /etc/mysql/conf.d/custom.cnf

chmod 644 /etc/mysql/conf.d/custom.cnf
chown mysql:mysql /etc/mysql/conf.d/custom.cnf


## Display configurations ##
echo "===== custom.cnf ====="
cat /etc/mysql/conf.d/custom.cnf


## Start MySQL ##
echo "===== launching mysql ====="
exec /usr/local/bin/docker-entrypoint.sh "$@"