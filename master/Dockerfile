ARG MYSQL_VERSION=8.0

FROM mysql:${MYSQL_VERSION}

COPY active.cnf /etc/mysql/conf.d/master.cnf

RUN chmod 644 /etc/mysql/conf.d/master.cnf