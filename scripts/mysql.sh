#!/bin/bash

source scripts/utils.sh

# Execute SQL inside a MySQL container ##
run_sql() {
    
    local container="$1"
    local sql="$2"

    docker exec "$container" \
        mysql \
        --no-defaults \
        -uroot \
        -p"$MYSQL_ROOT_PASSWORD" \
        -e "$sql"
}

run_sql_value() {

    local container="$1"
    local sql="$2"

    docker exec "$container" \
        mysql \
        --no-defaults \
        -uroot \
        -p"$MYSQL_ROOT_PASSWORD" \
        -Nse "$sql"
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

    local start_time=$(date +%s)
    local elapsed_time=0
    local output

    while true; do
        # Capture stdout and stderr
        output=$(docker exec "$container" \
            mysql \
            --no-defaults \
            -uroot \
            -p"$MYSQL_ROOT_PASSWORD" \
            -e "SELECT 1;" 2>&1)
        
        # Check if the query succeeded
        if [[ $? -eq 0 ]]; then
            break
        fi

        # Calculate time elapsed
        local current_time=$(date +%s)
        elapsed_time=$(( current_time - start_time ))

        # If 2 minutes (120 seconds) have passed and the error is Access Denied, exit with error
        if [[ $elapsed_time -ge 120 ]] && echo "$output" | grep -q "Access denied"; then
            error_exit "Access denied when connecting to MySQL: $output"
        fi

        info "Waiting for MySQL to accept SQL connections. Depending on the version of MySQL, this may take a few minutes..."
        sleep 2
    done

    success "MySQL is ready."
}

login_mysql() {

    print_header "Logging into MySQL..."

    local container
    container="$(get_current_container)"

    info "Connecting to Original Server MySQL container: $container"

    docker exec -it "$container" \
        mysql \
        --no-defaults \
        -uroot \
        -p
}


# Create replication use ##
create_replication_user() {

    if ! run_sql "$MASTER_CONTAINER" "
    CREATE USER IF NOT EXISTS '${REPLICATION_USER}'@'$SLAVE_HOST'
    IDENTIFIED BY '${REPLICATION_PASSWORD}';

    GRANT REPLICATION SLAVE, REPLICATION CLIENT
    ON *.*
    TO '${REPLICATION_USER}'@'$SLAVE_HOST';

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