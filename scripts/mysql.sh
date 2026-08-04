#!/bin/bash

source scripts/utils.sh

MASTER_CONTAINER="mysql-master"
SLAVE_CONTAINER="mysql-slave"


# Execute SQL inside a MySQL container ##
run_sql() {
    
    local container="$1"
    local sql="$2"

    docker exec "$container" \
        mysql \
        --no-defaults \
        -uroot \
        -p"$MYSQL_ROOT_PASSWORD" \
        -N \
        -e "$sql"
}


# Wait until MySQL is ready ##
wait_for_mysql() {

    print_header "Waiting for MySQL..."

    local container

    if [[ "$ROLE" == "master" ]]; then
        container="$MASTER_CONTAINER"
    else
        container="$SLAVE_CONTAINER"
    fi

    until docker exec "$container" \
        mysql \
        --no-defaults \
        -uroot \
        -p"$MYSQL_ROOT_PASSWORD" \
        -e "SELECT 1;" >/dev/null 2>&1
    do
        info "Waiting for MySQL to accept SQL connections..."
        sleep 2
    done

    success "MySQL is ready."
}


# Create replication use ##
create_replication_user() {

    if ! run_sql "$MASTER_CONTAINER" "
    CREATE USER IF NOT EXISTS '${REPLICATION_USER}'@'%';

    ALTER USER '${REPLICATION_USER}'@'%'
    IDENTIFIED
    BY '${REPLICATION_PASSWORD}';

    GRANT REPLICATION SLAVE, REPLICATION CLIENT
    ON *.*
    TO '${REPLICATION_USER}'@'%';

    FLUSH PRIVILEGES;
    "; then
        error_exit "Failed to create replication user."
    fi

    success "Replication user created."

}


# Create optional application user ##
create_optional_user() {

    if [[ -z "$APP_USER" ]]; then
        info "No application user specified."
        return
    fi

    info "Creating application user..."

    run_sql "$MASTER_CONTAINER" "
        CREATE USER IF NOT EXISTS '${APP_USER}'@'%'
        IDENTIFIED BY '${APP_PASSWORD}';

        GRANT ALL PRIVILEGES
        ON *.*
        TO '${APP_USER}'@'%'
        WITH GRANT OPTION;

        FLUSH PRIVILEGES;
    "

    success "Application user created."

}

# Check replication status ##
show_replication_status() {

    print_header "Replication Status"

    docker exec "$SLAVE_CONTAINER" \
        mysql \
        --no-defaults \
        -uroot \
        -p"$MYSQL_ROOT_PASSWORD" \
        -e "SHOW REPLICA STATUS\G"

}