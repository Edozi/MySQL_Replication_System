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

    print_header "Verifying Replication"

    if ! run_sql "$SLAVE_CONTAINER" \
        "SHOW REPLICA STATUS\G"
    then
        error_exit "Failed to verify replication."
    fi


    success "Replication is active and running."



}
