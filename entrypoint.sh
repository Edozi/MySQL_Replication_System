#!/bin/sh

set -e

cp /config/input.cnf /etc/mysql/conf.d/custom.cnf

chmod 644 /etc/mysql/conf.d/custom.cnf

chown mysql:mysql /etc/mysql/conf.d/custom.cnf

exec docker-entrypoint.sh mysqld