#!/bin/bash

source scripts/utils.sh

MASTER_CONTAINER="mysql-master"
SLAVE_CONTAINER="mysql-slave"

# get_replication_privilege() {

#     case "$MYSQL_VERSION" in
#         8.0*)
#             echo "REPLICATION SLAVE"
#             ;;
#         8.4*)
#             echo "REPLICATION SLAVE"
#             ;;
#         *)
#             error_exit "Unsupported MySQL version."
#             ;;
#     esac

# }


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


    # local privilege
    # privilege=$(get_replication_privilege)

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

    if [[ "$ROLE" == "master" ]]; then
        container="$MASTER_CONTAINER"
    else
        container="$SLAVE_CONTAINER"
    fi

    run_sql "$container" "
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

# get_master_status_sql() {

#     case "$MYSQL_VERSION" in
#         8.0*)
#             echo "SHOW MASTER STATUS;"
#             ;;
#         8.4*)
#             echo "SHOW BINARY LOG STATUS;"
#             ;;
#         *)
#             error_exit "Unsupported MySQL version."
#             ;;
#     esac

# }

# # Retrieve master's binary log status ##
# get_master_status() {

#     run_sql "$MASTER_CONTAINER" \
#         "SHOW BINARY LOG STATUS"

# }

# ## Getting the remote master status
# get_remote_master_status() {

#     docker exec "$SLAVE_CONTAINER" \
#         mysql \
#         --no-defaults \
#         -h"$MASTER_HOST" \
#         -u"$REPLICATION_USER" \
#         -p"$REPLICATION_PASSWORD" \
#         -N \
#         -e "SHOW BINARY LOG STATUS"
# }


# # Display server information ##
# show_server_info() {

#     print_header "MySQL Server Information"

#     run_sql "$MASTER_CONTAINER" "
#         SELECT VERSION();
#     "

# }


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

# ## Helper functions ##
# get_start_replication_sql() {

#     case "$MYSQL_VERSION" in

#         8.0*)
#             echo "START SLAVE;"
#             ;;

#         8.4*)
#             echo "START REPLICA;"
#             ;;

#     esac

# }

# ## Helper functions ##
# get_stop_replication_sql() {

#     case "$MYSQL_VERSION" in

#         8.0*)
#             echo "STOP SLAVE;"
#             ;;

#         8.4*)
#             echo "STOP REPLICA;"
#             ;;

#     esac

# }

# ## Helper functions ##
# get_show_replication_status_sql() {

#     case "$MYSQL_VERSION" in

#         8.0*)
#             echo "SHOW SLAVE STATUS\G"
#             ;;

#         8.4*)
#             echo "SHOW REPLICA STATUS\G"
#             ;;

#     esac

# }

# ## Helper functions ##
# get_change_replication_sql() {

#     local log_file="$1"
#     local log_pos="$2"

#     if [[ "$MYSQL_VERSION" == 8.0* ]]; then

# cat <<EOF
# STOP SLAVE;
# RESET SLAVE ALL;
# CHANGE MASTER TO
# MASTER_HOST='${MASTER_HOST}',
# MASTER_USER='${REPLICATION_USER}',
# MASTER_PASSWORD='${REPLICATION_PASSWORD}',
# MASTER_LOG_FILE='${log_file}',
# MASTER_LOG_POS=${log_pos};
# EOF

#     else

# cat <<EOF
# STOP REPLICA;
# RESET REPLICA ALL;
# CHANGE REPLICATION SOURCE TO
# SOURCE_HOST='${MASTER_HOST}',
# SOURCE_USER='${REPLICATION_USER}',
# SOURCE_PASSWORD='${REPLICATION_PASSWORD}',
# SOURCE_LOG_FILE='${log_file}',
# SOURCE_LOG_POS=${log_pos};
# EOF

#     fi

# }