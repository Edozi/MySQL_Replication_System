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

    # print_header "MASTER INFORMATION"

    # local status
    # local log_file
    # local log_pos

    # status=$(get_master_status) || \
    #     error_exit "Unable to retrieve MASTER status."

    # log_file=$(echo "$status" | awk '{print $1}')
    # log_pos=$(echo "$status" | awk '{print $2}')

    echo "Master Host       : $MASTER_HOST"
    echo "Replication User  : $REPLICATION_USER"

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

    until docker exec "$SLAVE_CONTAINER" \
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

    # info "Retrieving MASTER status..."

    # MASTER_STATUS=$(get_remote_master_status) || \
    #     error_exit "Unable to retrieve MASTER status."

    # [[ -z "$MASTER_STATUS" ]] && \
    #     error_exit "MASTER status is empty."

    # MASTER_LOG_FILE=$(echo "$MASTER_STATUS" | awk '{print $1}')
    # MASTER_LOG_POS=$(echo "$MASTER_STATUS" | awk '{print $2}')

    # [[ -z "$MASTER_LOG_FILE" ]] && \
    #     error_exit "MASTER log file not found."

    # [[ -z "$MASTER_LOG_POS" ]] && \
    #     error_exit "MASTER log position not found."

    # info "MASTER Log File : $MASTER_LOG_FILE"
    # info "MASTER Log Pos  : $MASTER_LOG_POS"

    if ! run_sql "$SLAVE_CONTAINER" \
        "STOP REPLICA;
            RESET REPLICA ALL;
            CHANGE REPLICATION SOURCE TO
            SOURCE_HOST='${MASTER_HOST}',
            SOURCE_USER='${REPLICATION_USER}',
            SOURCE_PASSWORD='${REPLICATION_PASSWORD}',
            SOURCE_AUTO_POSITION = 1;"
    then
        error_exit "Failed to configure replication."
    fi

    success "Replication configured."

}


# Start replication ##
start_replication() {

    info "Starting replication..."

    if ! run_sql "$SLAVE_CONTAINER" \
        "START REPLICA"
    then
        error_exit "Failed to start replication."
    fi

    success "Replication started."

}


# Verify replication ##
verify_replication() {

    # print_header "Verifying Replication"

    # if ! run_sql "$SLAVE_CONTAINER" \
    #     "SHOW REPLICA STATUS\G"
    # then
    #     error_exit "Failed to verify replication."
    # fi

    print_header "Verifying Replication"

    local io_running sql_running

    io_running=$(run_sql "$SLAVE_CONTAINER" "SHOW REPLICA STATUS\G" 2>/dev/null | grep -i "Replica_IO_Running:" | awk '{print $2}')
    sql_running=$(run_sql "$SLAVE_CONTAINER" "SHOW REPLICA STATUS\G" 2>/dev/null | grep -i "Replica_SQL_Running:" | awk '{print $2}')

    if [[ "$io_running" != "Yes" || "$sql_running" != "Yes" ]]; then
        error_exit "Replication is not active (IO: $io_running, SQL: $sql_running)."
    fi

    success "Replication is active and running."



}