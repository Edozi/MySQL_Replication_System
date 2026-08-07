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
    --replication-user repluser
    --replication-password replpassword

    Optional:
    --config-file <path>
    --app-user <username> (For Master only)
    --app-password <password> (For Master only)

    --- (Management Processes) ---
./install.sh --role master --action build
./install.sh --role master --action start
./install.sh --role master --action stop
./install.sh --role master --action restart
./install.sh --role master --action status
./install.sh --role master --action remove
./install.sh --role master --action rebuild

EOF

}

require_argument() {
    if [[ $# -lt 2 || -z "$2" || "$2" == --* ]]; then
        error_exit "Option '$1' requires a value."
    fi
}

## Parse command-line arguments ##
parse_arguments() {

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
                shift 2
                ;;

            --replication-password)
                require_argument "$@"
                REPLICATION_PASSWORD="$2"
                shift 2
                ;;

            --master-host)
                require_argument "$@"
                MASTER_HOST="$2"
                shift 2
                ;;

            --slave-host)
                require_argument "$@"
                SLAVE_HOST="$2"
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

    if [[ "$ROLE" == "master" ]]; then

        [[ -z "$SLAVE_HOST" ]] && \
            error_exit "Slave host is required."

    fi

    if [[ "$ROLE" == "slave" ]]; then

        warn_if_unused "--app-user" "$APP_USER"
        warn_if_unused "--app-password" "$APP_PASSWORD"
        warn_if_unused "--slave-host" "$SLAVE_HOST"

    fi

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


## Run all validations ##
validate_install_inputs() {

    validate_required_fields

    validate_role

    validate_mysql_version

    validate_optional_user

    validate_role_options

    validate_config_file

}


## Generate .env file ##
generate_env() {

    info "Generating .env file..."

    local env_file

    if [[ "$ROLE" == "master" ]]; then
        env_file=".env.master"
    else
        env_file=".env.slave"
    fi

cat > "$env_file" <<EOF
MYSQL_VERSION=$MYSQL_VERSION
MYSQL_ROOT_PASSWORD=$MYSQL_ROOT_PASSWORD
MYSQL_ROLE=$ROLE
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


########################################
# Create audit log file
########################################
create_log_file() {

    mkdir -p "$(dirname "$LOG_FILE")"

}

########################################
# Initialize audit log
########################################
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

