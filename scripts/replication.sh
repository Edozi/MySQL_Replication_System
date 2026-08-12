#!/bin/bash

source scripts/utils.sh
source scripts/mysql.sh


# Configure MASTER ##
configure_master() {

    print_header "Configuring MASTER"

    create_replication_user

    create_optional_user

    success "MASTER configured successfully."

}

## Showing the details of the master server ##
show_master_information() {
    echo "Replication User  : $REPLICATION_USER"
    echo "Master Host       : $MASTER_HOST"
    echo "Slave Host        : $SLAVE_HOST"
}


# Configure SLAVE ##
configure_slave() {

    print_header "Configuring SLAVE"

    wait_for_master

    configure_replication

    start_replication

    verify_replication

}


# Wait until MASTER is reachable ##
wait_for_master() {

    info "Waiting for MASTER..."

    local container
    container="$(get_current_container)"

    until docker exec "$container" \
        mysqladmin \
        --no-defaults \
        -h"$MASTER_HOST" \
        -u"$REPLICATION_USER" \
        -p"$REPLICATION_PASSWORD" \
        ping --silent
    do
        sleep 2
    done

    success "MASTER is reachable."

}


# Configure replication ##
configure_replication() {

    if ! run_sql "$(get_current_container)" \
        "STOP REPLICA;
            RESET REPLICA ALL;
            CHANGE REPLICATION SOURCE TO
            SOURCE_HOST='${MASTER_HOST}',
            SOURCE_USER='${REPLICATION_USER}',
            SOURCE_PASSWORD='${REPLICATION_PASSWORD}',
            SOURCE_AUTO_POSITION = 1,
            GET_SOURCE_PUBLIC_KEY = 1;"
    then
        error_exit "Failed to configure replication."
    fi

    success "Replication configured."

}


# Start replication ##
start_replication() {

    info "Starting replication..."

    if ! run_sql "$(get_current_container)" \
        "START REPLICA"
    then
        error_exit "Failed to start replication."
    fi

    success "Replication started."

}
    

## Stop replication ##
stop_replication() {

    print_header "Stopping replication..."

    if run_sql "$(get_current_container)" "STOP REPLICA;"; then
        success "Replication stopped successfully."
    else
        error_exit "Failed to stop replication."
    fi
}


# Verify replication ##
verify_replication() {

    print_header "Verifying Replication"

    local container
    container="$(get_current_container)"

    local status
    status=$(run_sql "$container" \
        "SHOW REPLICA STATUS\G")

    if [[ -z "$status" ]]; then
        error_exit "Replication is not configured."
    fi

    local io_running
    local sql_running
    local last_io_error
    local last_sql_error

    io_running=$(grep 'Replica_IO_Running:' <<< "$status" | awk -F': ' '{print $2}' | xargs)
    sql_running=$(grep 'Replica_SQL_Running:' <<< "$status" | awk -F': ' '{print $2}' | xargs)

    last_io_error=$(grep 'Last_IO_Error:' <<< "$status" | cut -d':' -f2- | xargs)
    last_sql_error=$(grep 'Last_SQL_Error:' <<< "$status" | cut -d':' -f2- | xargs)

    info "IO thread status: '$io_running'"
    info "SQL thread status: '$sql_running'"

    if [[ "$io_running" != "Yes" ]]; then
        warning "Replica I/O error detected: $last_io_error"
        error_exit "Replica I/O thread is not running."
    fi

    if [[ "$sql_running" != "Yes" ]]; then
        warning "Replica SQL error detected: $last_sql_error"
        error_exit "Replica SQL thread is not running."
    fi

    if [[ "$last_io_error" != "" ]]; then
        warning "Replica I/O error: $last_io_error"
        error_exit "Replication I/O error detected."
    fi

    if [[ "$last_sql_error" != "" ]]; then
        warning "Replica SQL error: $last_sql_error"
        error_exit "Replication SQL error detected."
    fi

    success "Replication verified successfully."
}


## Enable read-only mode ##
enable_read_only() {

    print_header "Enabling read-only mode..."

    local container
    container="$(get_current_container)"

    if ! run_sql "$container" "
        SET GLOBAL super_read_only = ON;
        SET GLOBAL read_only = ON;
    "; then
        error_exit "Failed to enable read-only mode."
    fi

    local read_only
    local super_read_only

    read_only=$(run_sql_value "$container" \
        "SELECT @@GLOBAL.read_only;")

    super_read_only=$(run_sql_value "$container" \
        "SELECT @@GLOBAL.super_read_only;")

    info "read_only=$read_only"
    info "super_read_only=$super_read_only"

    if [[ "$read_only" != "1" || "$super_read_only" != "1" ]]; then
        error_exit \
            "Failed to enable read-only mode. " \
            "read_only=$read_only, super_read_only=$super_read_only"
    fi

    
    success "Read-only mode enabled successfully."
}


## Disable read-only mode ##
disable_read_only() {

    print_header "Disabling read-only mode..."

    local container
    container="$(get_current_container)"

    if ! run_sql "$container" "
        SET GLOBAL super_read_only = OFF;
        SET GLOBAL read_only = OFF;
    "; then
        error_exit "Failed to disable read-only mode."
    fi

    local read_only
    local super_read_only

    read_only=$(run_sql_value "$container" \
        "SELECT @@GLOBAL.read_only;")

    super_read_only=$(run_sql_value "$container" \
        "SELECT @@GLOBAL.super_read_only;")

    info "read_only=$read_only"
    info "super_read_only=$super_read_only"

    if [[ "$read_only" != "0" || "$super_read_only" != "0" ]]; then
        error_exit \
            "Failed to disable read-only mode. " \
            "read_only=$read_only, super_read_only=$super_read_only"
    fi

    
    success "Read-only mode disabled successfully."
}


## Promote slave to master ##
promote_slave() {

    print_header "Promoting slave to master..."

    if ! run_sql "$(get_current_container)" "
        SELECT CASE
            WHEN @@GLOBAL.read_only = 0
             AND @@GLOBAL.super_read_only = 0
            THEN 1
            ELSE 0
        END AS writable;
    " | grep -q "1"; then

        error_exit "Server could not be promoted because it is still read-only."
    fi

    success "Slave successfully promoted to master."
}


## Update environment after promotion ##
update_environment_after_promotion() {

    print_header "Updating environment after promotion..."

    local env_file="$ENV_FILE"

    local old_master_host="$MASTER_HOST" 
    local old_master_container="$MASTER_CONTAINER" 
    
    local old_slave_host="$SLAVE_HOST" 
    local old_slave_container="$SLAVE_CONTAINER" 
    
    CURRENT_ROLE="master" 
    ROLE="master" 
    
    MASTER_HOST="$old_slave_host" 
    MASTER_CONTAINER="$old_slave_container" 
    
    SLAVE_HOST="$old_master_host" 
    SLAVE_CONTAINER="$old_master_container"

    cat > "$env_file" <<EOF
MYSQL_VERSION=$MYSQL_VERSION
MYSQL_ROOT_PASSWORD=$MYSQL_ROOT_PASSWORD

CURRENT_ROLE=$CURRENT_ROLE
CURRENT_HOST=$CURRENT_HOST

REPLICATION_USER=
REPLICATION_PASSWORD=

MASTER_HOST=$MASTER_HOST
MASTER_CONTAINER=$MASTER_CONTAINER

SLAVE_HOST=
SLAVE_CONTAINER=$SLAVE_CONTAINER

APP_USER=$APP_USER
APP_PASSWORD=$APP_PASSWORD

CONFIG_FILE=$CONFIG_FILE
EOF

    chmod 600 "$env_file"

    success "Environment updated successfully."
}


## Show promotion information ##
show_promotion_information() {

    print_header "Promotion completed"

    echo
    echo "The slave server has been promoted to master."
    echo
    echo "New Master"
    echo "-----------"
    echo "Host           : $CURRENT_HOST"
    echo "Container      : $MASTER_CONTAINER"
    echo
    echo "Former Master"
    echo "-------------"
    echo "Host           : $SLAVE_HOST"
    echo "Container      : $SLAVE_CONTAINER"
    echo
    echo "Replication"
    echo "-----------"
    echo "Replication is TO BE REINITIALIZED"
    echo
    echo "Application traffic should be directed to:"
    echo "$CURRENT_HOST"
    echo

    success "Promotion information displayed."
}


## Workflow to create replication after promotion ##
create_replication() {

    print_header "Creating replication client..."

    local container
    container="$(get_current_container)"

    info "Creating replication user '$REPLICATION_USER'..."
    info "Replication access restricted to: $SLAVE_HOST"

    if ! run_sql "$container" "
        CREATE USER IF NOT EXISTS
        '$REPLICATION_USER'@'$SLAVE_HOST'
        IDENTIFIED BY '$REPLICATION_PASSWORD';

        ALTER USER
        '$REPLICATION_USER'@'$SLAVE_HOST'
        IDENTIFIED BY '$REPLICATION_PASSWORD';

        GRANT REPLICATION SLAVE, REPLICATION CLIENT
        ON *.*
        TO '$REPLICATION_USER'@'$SLAVE_HOST';

        FLUSH PRIVILEGES;
    "; then

        error_exit "Failed to create replication client."
    fi

    success "Replication client created successfully."

    info "Verifying replication privileges..."

    if ! run_sql "$container" "
        SHOW GRANTS FOR
        '$REPLICATION_USER'@'$SLAVE_HOST'; 
        " >/dev/null 2>&1
    then

        error_exit "Failed to verify replication client."
    fi

    success "Replication client verified successfully."
}

## Updating environment after replication creation ##
update_environment_after_replication() {

    info "Updating environment file..."

    sed -i "s/^REPLICATION_USER=.*/REPLICATION_USER=$REPLICATION_USER/" "$ENV_FILE"
    sed -i "s/^REPLICATION_PASSWORD=.*/REPLICATION_PASSWORD=$REPLICATION_PASSWORD/" "$ENV_FILE"
    sed -i "s/^SLAVE_HOST=.*/SLAVE_HOST=$SLAVE_HOST/" "$ENV_FILE"

    success "Environment file updated successfully."
}

### Update environment after rejoin ##
update_environment_after_rejoin() {

    print_header "Updating environment after rejoin..."

    local env_file="$ENV_FILE"

    CURRENT_ROLE="slave"
    ROLE="slave"

    # The current server is now the slave.
    SLAVE_HOST="$CURRENT_HOST"

    # MASTER_HOST and MASTER_CONTAINER already identify
    # the new master.
    old_master_container="$MASTER_CONTAINER"
    MASTER_CONTAINER="$SLAVE_CONTAINER"

    SLAVE_CONTAINER="$old_master_container"

    

    cat > "$env_file" <<EOF
MYSQL_VERSION=$MYSQL_VERSION
MYSQL_ROOT_PASSWORD=$MYSQL_ROOT_PASSWORD

CURRENT_ROLE=$CURRENT_ROLE
CURRENT_HOST=$CURRENT_HOST

REPLICATION_USER=$REPLICATION_USER
REPLICATION_PASSWORD=$REPLICATION_PASSWORD

MASTER_HOST=$MASTER_HOST
MASTER_CONTAINER=$MASTER_CONTAINER

SLAVE_HOST=$SLAVE_HOST
SLAVE_CONTAINER=$SLAVE_CONTAINER

APP_USER=$APP_USER
APP_PASSWORD=$APP_PASSWORD

CONFIG_FILE=$CONFIG_FILE
EOF

    chmod 600 "$env_file"

    success "Environment updated successfully."
}
