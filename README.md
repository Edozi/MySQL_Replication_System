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
- Automatic replication configuration
- Replication verification
- Idempotent user creation
- Custom MySQL configuration support
- Promotion of Slave to Master if the original master is down
- Rejoining of the Master as a Slave server for replication

---

## Project Structure

```
.
├── install.sh
├── entrypoint.sh
├── logs
|   ├── mysql_replication_audit.log
├── scripts
│   ├── docker.sh
│   ├── mysql.sh
│   ├── replication.sh
│   ├── validation.sh
│   ├── utils.sh
│   └── ...
├── master
│   └── active.cnf
├── slave
│   └── active.cnf
├── docker-compose.master.yml
├── docker-compose.slave.yml
├── .env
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
    --action install \
    --mysql-version 8.0 \
    --root-password rootpassword \
    --master-host 192.168.**.** \
    --slave-host 192.168.**.** \
    --replication-user replicator \
    --replication-password replicationpassword \
    --app-user application \
    --app-password applicationpassword
```

The installer will:

- Build the Docker image
- Start the MySQL container
- Configure the Master
- Create the replication user using GTID mode from the default configuration file
- Create the optional application user
- Display the Master information

Example output:

```
MASTER INFORMATION

Replication User  : replicator
Master Host      : 192.168.**.***
Slave Host      : 192.168.**.***
```

---

## 3. Install the Slave

```bash
bash install.sh \
    --role slave \
    --action install \
    --mysql-version 8.0 \
    --root-password rootpassword \
    --master-host 192.168.56.101 \
    --slave-host 192.168.56.102 \
    --replication-user replicator \
    --replication-password replicationpassword \
```

The installer will:

- Build the Docker image
- Start the Slave container
- Wait for the Master
- Configure replication using Source Auto Position 1
- Start replication
- Verify replication status

---

# Managing Containers

```
bash install.sh --action login
```

```
bash install.sh --action start
```

```
bash install.sh --action stop
```

```
bash install.sh --action restart
```

```
bash install.sh --action rebuild
```

```
bash install.sh --action status
```

```
bash install.sh --action change-roleto-master
```

## Creating a new replication user on the new master

```bash
bash install.sh \
    --role master \
    --action create-replication \
    --slave-host 192.168.**.*** (new slave host IP) \
    --replication-user replicator \
    --replication-password replicationpassword \
```

---

##  Rejoining the former master as a new slave

```bash
bash install.sh \
    --role master \
    --action rejoin \
    --master-host 192.168.x.xxx (new master host IP) \
    --replication-user repluser \
    --replication-password replpassword \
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
bash install.sh --action login
```

Verify GTID mode initialization:

```sql
SHOW VARIABLES LIKE 'gtid_mode';
```

Connect to the Slave:

```bash
bash install.sh --action login
```

Verify replication:


```sql
SHOW REPLICA STATUS\G
```

Successful replication should report:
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