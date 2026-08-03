# MySQL Replication System

A Bash-based automation tool for deploying and configuring **MySQL Master–Slave (Master–Replica)** replication using Docker.

The project automates the installation, configuration, and initialization of MySQL replication across **two independent Linux machines**, each hosting its own Docker container. It supports both **MySQL 8.0.35+** and **MySQL 8.4.x**, automatically adapting to version-specific replication syntax.

---

## Features

- Automated installation of MySQL Master and Slave servers
- Supports MySQL **8.0.35+** and **8.4.x**
- Docker-based deployment
- Master and Slave deployed on separate Linux hosts
- Automatic replication user creation
- Optional application user creation
- Automatic retrieval of Master binary log information
- Automatic replication configuration
- Replication verification
- Version-aware SQL generation
- Idempotent user creation
- Custom MySQL configuration support

---

## Project Structure

```
.
├── install.sh
├── manage.sh
├── scripts
│   ├── docker.sh
│   ├── mysql.sh
│   ├── replication.sh
│   ├── validation.sh
│   ├── utils.sh
│   └── ...
├── master
│   ├── Dockerfile
│   └── active.cnf
├── slave
│   ├── Dockerfile
│   └── active.cnf
├── docker-compose.master.yml
├── docker-compose.slave.yml
├── .env.master
├── .env.slave
└── README.md
```

---

# Requirements

- Linux
- Docker Engine
- Docker Compose
- Bash

---

# Architecture

```
                 Network

        +----------------------+
        |                      |
        |                      |
+----------------+     +----------------+
| MASTER SERVER  |     | SLAVE SERVER   |
|                |     |                |
| Docker         |     | Docker         |
| mysql-master   |<----| mysql-slave    |
+----------------+     +----------------+
```

Each server runs independently on its own Linux machine.

The Slave connects to the Master using the Master's IP address.

---

# Installation

## 1. Clone the repository

```bash
git clone <repository>
cd replication-system
```

---

## 2. Install the Master

```bash
bash install.sh \
    --role master \
    --mysql-version 8.0 \
    --root-password rootpassword \
    --replication-user replicator \
    --replication-password replicationpassword \
    --app-user application \
    --app-password applicationpassword
```

The installer will:

- Build the Docker image
- Start the MySQL container
- Configure the Master
- Create the replication user
- Create the optional application user
- Display the Master information

Example output:

```
MASTER INFORMATION

Host Address      : 192.168.56.101
Replication User  : replicator
Binary Log File   : mysql-bin.000001
Binary Log Pos    : 157
```

---

## 3. Install the Slave

```bash
bash install.sh \
    --role slave \
    --mysql-version 8.0 \
    --root-password rootpassword \
    --replication-user replicator \
    --replication-password replicationpassword \
    --master-host 192.168.56.101
```

The installer will:

- Build the Docker image
- Start the Slave container
- Wait for the Master
- Retrieve the Master's binary log information
- Configure replication
- Start replication
- Verify replication status

---

# Managing Containers

```
bash install.sh start
```

```
bash install.sh stop
```

```
bash install.sh restart
```

```
bash install.sh rebuild
```

```
bash install.sh status
```

---

# MySQL Version Support

The installer automatically detects the selected version and uses the appropriate replication syntax.

## MySQL 8.0

Uses:

```
CHANGE MASTER TO
START SLAVE
STOP SLAVE
SHOW SLAVE STATUS
```

---

## MySQL 8.4

Uses:

```
CHANGE REPLICATION SOURCE TO
START REPLICA
STOP REPLICA
SHOW REPLICA STATUS
```

---

# Custom Configuration

A custom MySQL configuration file may be supplied during installation.

Example:

```bash
bash install.sh \
    --role master \
    --config-file custom.cnf
```

The configuration file is copied into the Docker image during build.

---

# Verification

Connect to the Master:

```bash
docker exec -it mysql-master mysql -uroot -p
```

Verify binary logging:

```sql
SHOW MASTER STATUS;
```

Connect to the Slave:

```bash
docker exec -it mysql-slave mysql -uroot -p
```

Verify replication:

For MySQL 8.0:

```sql
SHOW SLAVE STATUS\G
```

For MySQL 8.4:

```sql
SHOW REPLICA STATUS\G
```

Successful replication should report:

```
Slave_IO_Running: Yes
Slave_SQL_Running: Yes
```

or

```
Replica_IO_Running: Yes
Replica_SQL_Running: Yes
```

---

# Testing Replication

On the Master:

```sql
CREATE DATABASE company;

USE company;

CREATE TABLE employees (
    id INT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(100)
);

INSERT INTO employees(name)
VALUES ('Alice');
```

On the Slave:

```sql
USE company;

SELECT * FROM employees;
```

Expected result:

```
+----+-------+
| id | name  |
+----+-------+
| 1  | Alice |
+----+-------+
```

---

# Troubleshooting

### Replication user cannot connect

Verify:

```sql
SHOW GRANTS FOR 'replicator'@'%';
```

---

### Master not reachable

Ensure:

- The Master server is running.
- Port 3306 is accessible.
- The correct Master IP address is supplied.

---

### Replication not starting

Verify:

```sql
SHOW MASTER STATUS;
```

Then inspect:

```sql
SHOW SLAVE STATUS\G
```

or

```sql
SHOW REPLICA STATUS\G
```

Review the `Last_IO_Error` and `Last_SQL_Error` fields for diagnostic information.

---

# Technologies

- Bash
- Docker
- Docker Compose
- MySQL 8.0
- MySQL 8.4

---

# License

This project is provided for educational purposes and may be modified and distributed under the terms of the chosen project license.