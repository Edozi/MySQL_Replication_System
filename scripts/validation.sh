#!/bin/bash


## Display script usage ##
usage() {

cat <<EOF

Usage:
    --- (Installation Processes) ---
    Master:
    ./install.sh 
    --role master 
    --action install
    --mysql-version 8.0 
    --root-password root123 
    --master-host 192.168.x.xxx 
    --slave-host 192.168.x.xxx
    --replication-user repl 
    --replication-password replpass

    Slave:
    ./install.sh 
    --role slave 
    --action install
    --mysql-version 8.0 
    --root-password root123 
    --master-host 192.168.x.xxx 
    --slave-host 192.168.x.xxx
    --replication-user repluser
    --replication-password replpassword

    
    Optional:
    --config-file <path>
    --app-user <username> (For Master only)
    --app-password <password> (For Master only)

    --- (Management Processes) ---
    Creating a replication client on the new master after promotion:
    ./install.sh 
    --role master 
    --action create-replication
    --slave-host 192.168.x.xxx 
    --replication-user repluser
    --replication-password replpassword

    Rejoining the former master as a new slave:
    ./install.sh 
    --role master 
    --action rejoin
    --master-host 192.168.x.xxx 
    --replication-user repluser
    --replication-password replpassword


./install.sh --role master/slave --action login
./install.sh --role master/slave --action build
./install.sh --role master/slave --action start
./install.sh --role master/slave --action stop
./install.sh --role master/slave --action restart
./install.sh --role master/slave --action status
./install.sh --role master/slave --action remove
./install.sh --role master/slave --action rebuild

./install.sh --role slave --action promote

EOF

}

require_argument() {
    if [[ $# -lt 2 || -z "$2" || "$2" == --* ]]; then
        error_exit "Option '$1' requires a value."
    fi
}

## Parse command-line arguments ##
parse_arguments() {

    
    REPLICATION_USER_PROVIDED=false
    REPLICATION_PASSWORD_PROVIDED=false
    MASTER_HOST_PROVIDED=false
    SLAVE_HOST_PROVIDED=false
    

    if [[ $# -eq 0 ]]; then
        usage
        error_exit "No arguments were provided."
    fi

    while [[ $# -gt 0 ]]; do

        case "$1" in

            --role)
                require_argument "$@"
                ROLE="$2"
                shift 2
                ;;

            --action)
                require_argument "$@"
                ACTION="$2"
                shift 2
                ;;

            --mysql-version)
                require_argument "$@"
                MYSQL_VERSION="$2"
                shift 2
                ;;

            --root-password)
                require_argument "$@"
                MYSQL_ROOT_PASSWORD="$2"
                shift 2
                ;;

            --replication-user)
                require_argument "$@"
                REPLICATION_USER="$2"
                REPLICATION_USER_PROVIDED=true
                shift 2
                ;;

            --replication-password)
                require_argument "$@"
                REPLICATION_PASSWORD="$2"
                REPLICATION_PASSWORD_PROVIDED=true
                shift 2
                ;;

            --master-host)
                require_argument "$@"
                MASTER_HOST="$2"
                MASTER_HOST_PROVIDED=true
                shift 2
                ;;

            --slave-host)
                require_argument "$@"
                SLAVE_HOST="$2"
                SLAVE_HOST_PROVIDED=true
                shift 2
                ;;

            --config-file)
                require_argument "$@"
                CONFIG_FILE="$2"
                shift 2
                ;;

            --app-user)
                require_argument "$@"
                APP_USER="$2"
                shift 2
                ;;

            --app-password)
                require_argument "$@"
                APP_PASSWORD="$2"
                shift 2
                ;;

            -h|--help)
                usage
                exit 0
                ;;

            *)
                usage
                error_exit "Unknown argument: $1"
                ;;

        esac

    done

}


## Validate required fields ##
validate_required_fields() {

    [[ -z "$ROLE" ]] && error_exit "Role is required."

    [[ -z "$MYSQL_VERSION" ]] && \
        error_exit "MySQL version is required."

    [[ -z "$MYSQL_ROOT_PASSWORD" ]] && \
        error_exit "Root password is required."

    [[ -z "$MASTER_HOST" ]] && \
            error_exit "Master host is required."

    [[ -z "$SLAVE_HOST" ]] && \
            error_exit "Slave host is required."

    [[ -z "$REPLICATION_USER" ]] && \
            error_exit "Replication user is required."

    [[ -z "$REPLICATION_PASSWORD" ]] && \
            error_exit "Replication password is required."


}


## Validate role ##
validate_role() {

    case "$ROLE" in
        master|slave)
            ;;
        *)
            error_exit "Role must be 'master' or 'slave'."
            ;;
    esac

}


## Validate MySQL version ##
validate_mysql_version() {

    case "$MYSQL_VERSION" in

        8.0)
            # Latest 8.0.x image
            ;;

        8.0.*)
            local patch="${MYSQL_VERSION##*.}"

            if (( patch < 35 )); then
                error_exit "MySQL 8.0.35 or later is required."
            fi
            ;;

        8.4)
            # Latest 8.4.x image
            ;;

        8.4.*)
            ;;

        *)
            error_exit "Supported versions are MySQL 8.0 (or 8.0.35+), and all 8.4.x versions."
            ;;

    esac

}

## Helper function to warn if an option is provided but not required for the current role ##
warn_if_unused() {

    local option="$1"
    local value="$2"

    if [[ -n "$value" ]]; then
        warning "'$option' is not required when ROLE=slave. The supplied value will be ignored."
    fi

}


## Validate role-specific options ##
validate_role_options() {

    if [[ "$ROLE" == "slave" ]]; then

        warn_if_unused "--app-user" "$APP_USER"
        warn_if_unused "--app-password" "$APP_PASSWORD"

    fi

    # Action-specific validation
    case "$ACTION" in

        promote)
            if [[ "$ROLE" != "slave" ]]; then
                error_exit \
                    "The 'promote' action can only be performed on a slave server."
            fi
            ;;

        rejoin)
            if [[ "$ROLE" != "master" ]]; then
                error_exit \
                    "The 'rejoin' action can only be performed on a master server."
            fi
            ;;

    esac

}


## Validate optional application user ##
validate_optional_user() {

    if [[ -n "$APP_USER" && -z "$APP_PASSWORD" ]]; then
        error_exit "Application password is required."
    fi

    if [[ -z "$APP_USER" && -n "$APP_PASSWORD" ]]; then
        error_exit "Application user is required."
    fi

}


## Validate custom configuration file ##
validate_config_file() {

    if [[ -n "$CONFIG_FILE" && ! -f "$CONFIG_FILE" ]]; then
        error_exit "Configuration file '$CONFIG_FILE' does not exist."
    fi

}

select_config_file() {

    if [[ -n "$CONFIG_FILE" ]]; then

        info "Using custom MySQL configuration."

        CONFIG_FILE="$CONFIG_FILE"

    else

        info "Using default MySQL configuration."

        if [[ "$ROLE" == "master" ]]; then
            CONFIG_FILE="./master/default.cnf"
        else
            CONFIG_FILE="./slave/default.cnf"
        fi

    fi

    export CONFIG_FILE
}

## Validate that the current CLI role matches the stored role in the .env file ##
validate_current_role() {

    local env_file
    local stored_role

    env_file="$(get_env_file)"

    if [[ ! -f "$env_file" ]]; then
        error_exit "Environment file '$env_file' does not exist."
    fi

    stored_role=$(grep '^CURRENT_ROLE=' "$env_file" | cut -d '=' -f2-)

    if [[ -z "$stored_role" ]]; then
        error_exit "CURRENT_ROLE is missing from $env_file."
    fi

    if [[ "$ROLE" != "$stored_role" ]]; then
        error_exit \
            "Role mismatch: CLI specifies '$ROLE', but environment specifies '$stored_role'."
    fi
}


## Validate replica status ##
validate_replica_status() {

    info "Validating replica status..."

    local status

    local container
    container="$(get_current_container)"

    status=$(run_sql "$container" \
            "SHOW REPLICA STATUS\G")

    if [[ -z "$status" ]]; then
        error_exit "This server is not configured as a replica."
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

    if [[ "$io_running" == "Yes" ]]; then
        error_exit "Replica I/O thread is still running so MASTER is still available."
    fi

    if [[ "$sql_running" != "Yes" ]]; then
        error_exit "Replica SQL thread is not running."
    fi

    success "Replication status is down."
}


## Validate GTID state for promotion ##
validate_gtid_for_promotion() {

    info "Validating GTID configuration..."

    local gtid_mode

    local container
    container="$(get_current_container)"

    gtid_mode=$(run_sql_value "$container" \
        "SELECT @@GLOBAL.gtid_mode;")

    info "GTID mode returned: '$gtid_mode'"

    if [[ "$gtid_mode" != "ON" ]]; then
        error_exit \
            "GTID mode is not enabled. Promotion cannot continue."
    fi

    local gtid_executed

    gtid_executed=$(run_sql_value "$container" \
        "SELECT @@GLOBAL.gtid_executed;")

    if [[ -z "$gtid_executed" ]]; then
        error_exit \
            "No executed GTID set was found. Promotion cannot continue."
    fi

    success "GTID state is valid."
}

validate_gtid_for_rejoin() {

    info "Validating GTID configuration..."

    local container
    container="$(get_current_container)"

    local gtid_mode
    gtid_mode=$(run_sql "$container" \
        "SELECT @@GLOBAL.gtid_mode;" | tail -n 1 | xargs)

    info "GTID mode returned: '$gtid_mode'"

    if [[ "$gtid_mode" != "ON" ]]; then
        error_exit \
            "GTID mode is not enabled. Rejoin cannot continue."
    fi

    local gtid_executed
    gtid_executed=$(run_sql "$container" \
        "SELECT @@GLOBAL.gtid_executed;" | tail -n 1 | xargs)

    if [[ -z "$gtid_executed" ]]; then
        error_exit \
            "No executed GTID set was found. Rejoin cannot continue."
    fi

    success "GTID state is valid."
}


## Validate GTID state ##
validate_gtid_state() {

    local operation="$1"

    case "$operation" in

        promote)
            validate_gtid_for_promotion
            ;;

        rejoin)
            validate_gtid_for_rejoin
            ;;

        *)
            error_exit "Unknown GTID validation operation: $operation"
            ;;

    esac
}


## Run all validations for the installation action ##
validate_install_inputs() {

    validate_required_fields

    validate_role

    validate_mysql_version

    validate_optional_user

    validate_role_options

    validate_config_file

}

## Run all validations for the promotion action ##
validate_promote() {

    info "Validating promotion..."

    validate_role_options
    validate_current_role
    validate_replica_status
    validate_gtid_state "promote"

    success "Promotion validation completed successfully."
}



## Confirm promotion ##
confirm_promotion() {

    echo "------------------------"
    warning "You are about to promote this slave server to MASTER."
    warning "This operation will change the replication topology."
    echo "------------------------"

    read -r -p "Do you want to continue? [yes/no]: " confirmation

    case "$confirmation" in
        yes|YES|Yes)
            info "Promotion confirmed."
            ;;

        no|NO|No)
            info "Promotion cancelled by user."
            exit 0
            ;;

        *)
            error_exit "Invalid response. Please enter 'yes' or 'no'."
            ;;
    esac
}

## Generate .env file ##
generate_env() {

    info "Generating .env file..."

    local env_file

    env_file="$(get_env_file)"

cat > "$env_file" <<EOF
MYSQL_VERSION=$MYSQL_VERSION
MYSQL_ROOT_PASSWORD=$MYSQL_ROOT_PASSWORD

CURRENT_ROLE=$ROLE
CURRENT_HOST=$(get_current_host)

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

    success ".env file generated successfully."

}



## Create audit log file ##
create_log_file() {

    mkdir -p "$(dirname "$LOG_FILE")"

}


## Initialize audit log ##
initialize_installation_log() {

    local client_source="LOCAL"

    if [[ -n "$SSH_CONNECTION" ]]; then
        client_source=$(awk '{print $1}' <<< "$SSH_CONNECTION")
    fi

    local server_ip

    if command -v hostname >/dev/null 2>&1; then
        server_ip=$(hostname -I 2>/dev/null | awk '{print $1}')
    fi

    # Fallback for systems where hostname -I is unavailable
    if [[ -z "$server_ip" ]]; then
        server_ip=$(ip route get 1.1.1.1 2>/dev/null | awk '/src/ {print $7}')
    fi

    # Final fallback
    [[ -z "$server_ip" ]] && server_ip="UNKNOWN"

    cat >> "$LOG_FILE" <<EOF

================================================================================
Operation ID      : $OPERATION_ID
Timestamp         : $(date '+%Y-%m-%d %H:%M:%S %Z')
Action            : $ACTION
Status            : STARTED

Executed By       : $(whoami)
Hostname          : $(hostname)

Client Source     : $client_source
Server IP         : $server_ip

Role              : $ROLE
MySQL Version     : $MYSQL_VERSION

Master Host       : $MASTER_HOST
Slave Host        : $SLAVE_HOST

Master Container  : $MASTER_CONTAINER
Slave Container   : $SLAVE_CONTAINER

--------------------------------------------------------------------------------
EOF

}

## Validating replication client creation ##
validate_create_replication() {

    info "Validating replication client configuration..."

    if [[ "$CURRENT_ROLE" != "master" ]]; then
        error_exit "Replication client can only be created on a master server."
    fi

    if [[ "$SLAVE_HOST_PROVIDED" != true ]]; then
        error_exit \
            "--slave-host is required when creating a replication client."
    fi

    if [[ "$REPLICATION_USER_PROVIDED" != true ]]; then
        error_exit \
            "--replication-user is required."
    fi

    if [[ "$REPLICATION_PASSWORD_PROVIDED" != true ]]; then
        error_exit \
            "--replication-password is required."
    fi

    success "Replication client configuration is valid."
}


## Validating rejoin operation ##
validate_rejoin() {

    info "Validating rejoin configuration..."

    validate_role_options

    if [[ "$MASTER_HOST_PROVIDED" != true ]]; then
        error_exit \
            "--master-host must be explicitly provided when rejoining."
    fi

    if [[ "$REPLICATION_USER_PROVIDED" != true ]]; then
        error_exit \
            "--replication-user must be explicitly provided when rejoining."
    fi

    if [[ "$REPLICATION_PASSWORD_PROVIDED" != true ]]; then
        error_exit \
            "--replication-password must be explicitly provided when rejoining."
    fi

    validate_gtid_state "rejoin"

    

    success "Rejoin configuration is valid."
}

## Confirm rejoin ##
confirm_rejoin() {

    echo "------------------------"
    warning "You are about to rejoin this server as a slave."
    warning "This operation will change the replication topology."
    echo "------------------------"
    warning "MAKE SURE THAT THE REPLICATION CLIENT HAS BEEN CONFIGURED TO ALLOW THIS SERVER ACCESS."
    echo "------------------------"

    read -r -p "Do you want to continue? [yes/no]: " confirmation

    case "$confirmation" in
        yes|YES|Yes)
            info "Rejoin confirmed."
            ;;

        no|NO|No)
            info "Rejoin cancelled by user."
            exit 0
            ;;

        *)
            error_exit "Invalid response. Please enter 'yes' or 'no'."
            ;;
    esac
}
