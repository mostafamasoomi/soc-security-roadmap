# 🔒 راهنمای Security Hardening
## Network Security Hardening Guide

**تاریخ:** 2026-07-07  
**Version:** 1.0

---

## فهرست مطالب

1. [Linux Server Hardening](#۱-linux-server-hardening)
2. [SSH Hardening](#۲-ssh-hardening)
3. [Firewall Hardening](#۳-firewall-hardening)
4. [Docker Security](#۴-docker-security)
5. [Wazuh Manager Hardening](#۵-wazuh-manager-hardening)
6. [Network Device Hardening](#۶-network-device-hardening)

---

## ۱. Linux Server Hardening

### ۱.۱ System Updates

```bash
# Ubuntu/Debian
apt update && apt upgrade -y
apt install -y unattended-upgrades
dpkg-reconfigure -plow unattended-upgrades

# RHEL/CentOS
yum update -y
yum install -y yum-cron
```

### ۱.۲ Disable Unnecessary Services

```bash
# Disable services
systemctl disable avahi-daemon cups bluetooth ModemManager postfix rpcbind

# Stop services
systemctl stop avahi-daemon cups bluetooth ModemManager postfix rpcbind

# Remove unnecessary packages
apt remove -y telnet ftp rsh-client rsh-server talk telnetd
```

### ۱.۳ Kernel Hardening

```bash
cat > /etc/sysctl.d/99-security.conf << 'EOF'
# IP Spoofing protection
net.ipv4.conf.all.rp_filter = 1
net.ipv4.conf.default.rp_filter = 1

# Ignore ICMP redirects
net.ipv4.conf.all.accept_redirects = 0
net.ipv4.conf.default.accept_redirects = 0
net.ipv4.conf.all.send_redirects = 0
net.ipv4.conf.default.send_redirects = 0
net.ipv6.conf.all.accept_redirects = 0
net.ipv6.conf.default.accept_redirects = 0

# Ignore Source Routed packets
net.ipv4.conf.all.accept_source_route = 0
net.ipv4.conf.default.accept_source_route = 0
net.ipv6.conf.all.accept_source_route = 0
net.ipv6.conf.default.accept_source_route = 0

# SYN flood protection
net.ipv4.tcp_syncookies = 1
net.ipv4.tcp_max_syn_backlog = 2048
net.ipv4.tcp_synack_retries = 2

# Log Martian packets
net.ipv4.conf.all.log_martians = 1
net.ipv4.conf.default.log_martians = 1

# Ignore ICMP broadcast requests
net.ipv4.icmp_echo_ignore_broadcasts = 1

# Ignore bogus ICMP errors
net.ipv4.icmp_ignore_bogus_error_responses = 1

# Disable IPv6 if not needed
net.ipv6.conf.all.disable_ipv6 = 1
net.ipv6.conf.default.disable_ipv6 = 1

# Disable IP forwarding
net.ipv4.ip_forward = 0
net.ipv6.conf.all.forwarding = 0

# Disable core dumps
fs.suid_dumpable = 0

# Randomize VA space
kernel.randomize_va_space = 2

# Restrict dmesg
kernel.dmesg_restrict = 1

# Restrict perf
kernel.perf_event_paranoid = 3

# Restrict ptrace
kernel.yama.ptrace_scope = 1
EOF

sysctl -p /etc/sysctl.d/99-security.conf
```

### ۱.۴ File Permissions

```bash
# Critical file permissions
chmod 600 /etc/shadow
chmod 644 /etc/passwd
chmod 644 /etc/group
chmod 600 /etc/gshadow
chmod 700 /root
chmod 600 /root/.ssh/authorized_keys
chmod 700 /root/.ssh
chmod 600 /etc/ssh/sshd_config
chmod 600 /etc/sudoers
chmod 750 /etc/sudoers.d

# Remove world-writable files
find / -xdev -type f -perm -0002 -exec chmod o-w {} \;

# Remove SUID/SGID files (except necessary ones)
find / -xdev -type f -perm -4000 -not -path "/usr/bin/sudo" -not -path "/usr/bin/su" -not -path "/usr/bin/passwd" -not -path "/usr/bin/newgrp" -not -path "/usr/bin/chsh" -not -path "/usr/bin/chfn" -exec chmod u-s {} \;
find / -xdev -type f -perm -2000 -exec chmod g-s {} \;

# Set proper umask
echo "umask 027" >> /etc/profile
```

### ۱.۵ User Account Security

```bash
# Set password policies
cat > /etc/security/pwquality.conf << 'EOF'
minlen = 12
dcredit = -1
ucredit = -1
lcredit = -1
ocredit = -1
maxrepeat = 3
maxclassrepeat = 4
gecoscheck = 1
dictcheck = 1
usercheck = 1
enforcing = 1
retry = 3
EOF

# Set login def
sed -i 's/^PASS_MAX_DAYS.*/PASS_MAX_DAYS   90/' /etc/login.defs
sed -i 's/^PASS_MIN_DAYS.*/PASS_MIN_DAYS   7/' /etc/login.defs
sed -i 's/^PASS_MIN_LEN.*/PASS_MIN_LEN    12/' /etc/login.defs
sed -i 's/^PASS_WARN_AGE.*/PASS_WARN_AGE   14/' /etc/login.defs

# Disable unused accounts
for user in games ftp gnats irc list news uucp; do
    userdel -r $user 2>/dev/null || true
done

# Lock accounts without passwords
passwd -l games 2>/dev/null || true
passwd -l ftp 2>/dev/null || true
```

### ۱.۶ Audit Configuration

```bash
# Install auditd
apt install -y auditd

# Configure audit rules
cat > /etc/audit/rules.d/security.rules << 'EOF'
# Monitor authentication events
-w /var/log/auth.log -p wa -k auth_log
-w /var/log/syslog -p wa -k syslog

# Monitor user/group changes
-w /etc/passwd -p wa -k user_mod
-w /etc/shadow -p wa -k user_mod
-w /etc/group -p wa -k user_mod
-w /etc/gshadow -p wa -k user_mod
-w /etc/security/opasswd -p wa -k user_mod

# Monitor sudo usage
-w /etc/sudoers -p wa -k sudoers
-w /etc/sudoers.d -p wa -k sudoers

# Monitor SSH config
-w /etc/ssh/sshd_config -p wa -k ssh_config

# Monitor cron
-w /etc/crontab -p wa -k cron
-w /etc/cron.d -p wa -k cron
-w /var/spool/cron -p wa -k cron

# Monitor network configuration
-w /etc/hosts -p wa -k network_config
-w /etc/network -p wa -k network_config
-w /etc/sysconfig/network -p wa -k network_config

# Monitor system startup
-w /etc/init.d -p wa -k startup
-w /etc/systemd -p wa -k startup

# Monitor Docker
-w /usr/bin/docker -p wa -k docker
-w /etc/docker -p wa -k docker
-w /var/run/docker.sock -p wa -k docker

# Monitor Wazuh
-w /var/ossec -p wa -k wazuh
-w /etc/ossec.conf -p wa -k wazuh

# Log all commands
-a always,exit -F arch=b64 -S execve -k commands
-a always,exit -F arch=b32 -S execve -k commands

# Log privileged commands
-a always,exit -F arch=b64 -S setuid -S setgid -k priv_esc
-a always,exit -F arch=b32 -S setuid -S setgid -k priv_esc

# Log file deletions
-a always,exit -F arch=b64 -S unlink -S unlinkat -S rename -S renameat -F auid>=1000 -F auid!=4294967295 -k file_delete
-a always,exit -F arch=b32 -S unlink -S unlinkat -S rename -S renameat -F auid>=1000 -F auid!=4294967295 -k file_delete

# Log network connections
-a always,exit -F arch=b64 -S connect -F a2=16 -k network_connect
-a always,exit -F arch=b32 -S connect -F a2=16 -k network_connect
EOF

# Restart auditd
service auditd restart
```

### ۱.۷ AppArmor/SELinux

```bash
# Install AppArmor
apt install -y apparmor apparmor-utils

# Enable AppArmor
aa-enforce /etc/apparmor.d/*

# Or for SELinux (RHEL/CentOS)
# yum install -y policycoreutils selinux-basics
# selinux-activate
# setenforce 1
```

---

## ۲. SSH Hardening

### ۲.۱ SSH Configuration

```bash
cat > /etc/ssh/sshd_config.d/hardened.conf << 'EOF'
# SSH Hardening Configuration

# Protocol
Protocol 2

# Authentication
PermitRootLogin prohibit-password
PubkeyAuthentication yes
PasswordAuthentication no
PermitEmptyPasswords no
ChallengeResponseAuthentication no
UsePAM yes

# Security
MaxAuthTries 3
MaxSessions 3
LoginGraceTime 30
ClientAliveInterval 300
ClientAliveCountMax 2

# Key exchange
KexAlgorithms curve25519-sha256@libssh.org,ecdh-sha2-nistp256,ecdh-sha2-nistp384,ecdh-sha2-nistp521,diffie-hellman-group-exchange-sha256

# Ciphers
Ciphers chacha20-poly1305@openssh.com,aes256-gcm@openssh.com,aes128-gcm@openssh.com,aes256-ctr,aes192-ctr,aes128-ctr

# MACs
MACs hmac-sha2-512-etm@openssh.com,hmac-sha2-256-etm@openssh.com,hmac-sha2-512,hmac-sha2-256

# Host keys
HostKey /etc/ssh/ssh_host_ed25519_key
HostKey /etc/ssh/ssh_host_rsa_key

# Logging
SyslogFacility AUTH
LogLevel VERBOSE

# Forwarding
AllowTcpForwarding no
AllowAgentForwarding no
GatewayPorts no
X11Forwarding no

# Misc
PrintMotd no
PrintLastLog yes
TCPKeepAlive no
UseDNS no
PermitUserEnvironment no
EOF

# Restart SSH
systemctl restart sshd
```

### ۲.۷ SSH Key Management

```bash
# Generate strong SSH keys
ssh-keygen -t ed25519 -C "admin@wazuh-security" -f /root/.ssh/id_ed25519
ssh-keygen -t rsa -b 4096 -C "admin@wazuh-security" -f /root/.ssh/id_rsa

# Set proper permissions
chmod 700 /root/.ssh
chmod 600 /root/.ssh/authorized_keys
chmod 600 /root/.ssh/id_ed25519
chmod 644 /root/.ssh/id_ed25519.pub
```

---

## ۳. Firewall Hardening

### ۳.۱ iptables Rules

```bash
#!/bin/bash
# Firewall Hardening Script

# Flush existing rules
iptables -F
iptables -X
iptables -Z

# Default policies
iptables -P INPUT DROP
iptables -P FORWARD DROP
iptables -P OUTPUT ACCEPT

# Allow loopback
iptables -A INPUT -i lo -j ACCEPT
iptables -A OUTPUT -o lo -j ACCEPT

# Allow established connections
iptables -A INPUT -m state --state ESTABLISHED,RELATED -j ACCEPT

# Allow SSH (hardened)
iptables -A INPUT -p tcp --dport 22 -m state --state NEW -m recent --set --name SSH
iptables -A INPUT -p tcp --dport 22 -m state --state NEW -m recent --update --seconds 60 --hitcount 4 --name SSH -j DROP
iptables -A INPUT -p tcp --dport 22 -j ACCEPT

# Allow Wazuh Manager ports
iptables -A INPUT -p tcp --dport 1514 -j ACCEPT  # Agent communication
iptables -A INPUT -p tcp --dport 1515 -j ACCEPT  # Agent enrollment
iptables -A INPUT -p tcp --dport 55000 -j ACCEPT # API
iptables -A INPUT -p tcp --dport 2057 -j ACCEPT  # Dashboard

# Allow syslog
iptables -A INPUT -p udp --dport 514 -s 172.16.0.0/12 -j ACCEPT
iptables -A INPUT -p udp --dport 514 -s 10.0.0.0/8 -j ACCEPT

# Allow ICMP (rate limited)
iptables -A INPUT -p icmp --icmp-type echo-request -m limit --limit 1/s --limit-burst 4 -j ACCEPT
iptables -A INPUT -p icmp --icmp-type echo-request -j DROP

# Log and drop everything else
iptables -A INPUT -m limit --limit 5/min -j LOG --log-prefix "IPTables-Dropped: " --log-level 4
iptables -A INPUT -j DROP

# Save rules
iptables-save > /etc/iptables/rules.v4
ip6tables-save > /etc/iptables/rules.v6
```

### ۳.۲ nftables Rules

```bash
#!/usr/sbin/nft -f
# nftables firewall rules

flush ruleset

table inet filter {
    chain input {
        type filter hook input priority filter; policy drop;
        
        # Allow established connections
        ct state established,related accept
        
        # Allow loopback
        iif lo accept
        
        # Allow SSH (rate limited)
        tcp dport 22 ct state new meter ssh_meter { ip saddr limit rate 3/minute burst 5 packets } accept
        tcp dport 22 ct state new drop
        
        # Allow Wazuh ports
        tcp dport { 1514, 1515, 55000, 2057 } accept
        
        # Allow syslog
        udp dport 514 ip saddr { 172.16.0.0/12, 10.0.0.0/8 } accept
        
        # ICMP (rate limited)
        icmp type echo-request limit rate 1/second burst 4 packets accept
        
        # Log dropped
        limit rate 5/minute log prefix "nftables-Dropped: " level warn
        drop
    }
    
    chain forward {
        type filter hook forward priority filter; policy drop;
    }
    
    chain output {
        type filter hook output priority filter; policy accept;
    }
}
```

---

## ۴. Docker Security

### ۴.۱ Docker Daemon Configuration

```json
{
  "icc": false,
  "log-driver": "json-file",
  "log-opts": {
    "max-size": "10m",
    "max-file": "3"
  },
  "no-new-privileges": true,
  "userns-remap": "default",
  "live-restore": true,
  "userland-proxy": false,
  "default-ulimits": {
    "nofile": {
      "Name": "nofile",
      "Hard": 64000,
      "Soft": 32000
    }
  },
  "seccomp-profile": "/etc/docker/seccomp.json"
}
```

### ۴.۲ Docker Container Security

```bash
# Run containers with security options
docker run \
  --read-only \
  --security-opt no-new-privileges:true \
  --cap-drop ALL \
  --cap-add NET_BIND_SERVICE \
  --pids-limit 100 \
  --memory 512m \
  --cpus 1 \
  --user 1000:1000 \
  --tmpfs /tmp:rw,noexec,nosuid \
  your-image

# Scan images for vulnerabilities
docker scan your-image
trivy image your-image
```

---

## ۵. Wazuh Manager Hardening

### ۵.۱ Wazuh Configuration

```xml
<ossec_config>
  <!-- Disable unnecessary features -->
  <global>
    <email_notification>yes</email_notification>
    <email_to>admin@example.com</email_to>
    <smtp_server>smtp.example.com</smtp_server>
    <email_from>wazuh@example.com</email_from>
  </global>
  
  <!-- Agent communication encryption -->
  <remote>
    <connection>secure</connection>
    <port>1514</port>
    <protocol>tcp</protocol>
    <ssl_agent_ca>/var/ossec/etc/sslagent/ca.pem</ssl_agent_ca>
    <ssl_agent_cert>/var/ossec/etc/sslagent/agent.pem</ssl_agent_cert>
    <ssl_agent_key>/var/ossec/etc/sslagent/agent.key</ssl_agent_key>
    <ssl_manager>/var/ossec/etc/sslmanager.key</ssl_manager>
    <ssl_manager_cert>/var/ossec/etc/sslmanager.cert</ssl_manager_cert>
    <ssl_auto_negotiate>yes</ssl_auto_negotiate>
  </remote>
  
  <!-- Limit API access -->
  <remote>
    <connection>syslog</connection>
    <port>514</port>
    <allowed-ips>172.16.0.0/12</allowed-ips>
  </remote>
  
  <!-- Enable all security features -->
  <syscheck>
    <disabled>no</disabled>
    <frequency>43200</frequency>
    <scan_on_start>yes</scan_on_start>
    <alert_new_files>yes</alert_new_files>
    <auto_ignore>no</auto_ignore>
  </syscheck>
  
  <rootcheck>
    <disabled>no</disabled>
    <check_files>yes</check_files>
    <check_trojans>yes</check_trojans>
    <check_dev>yes</check_dev>
    <check_sys>yes</check_sys>
    <check_pids>yes</check_pids>
    <check_ports>yes</check_ports>
    <frequency>43200</frequency>
  </rootcheck>
  
  <!-- Active Response -->
  <active-response>
    <disabled>no</disabled>
    <command>firewall-drop</command>
    <location>local</location>
  </active-response>
  
  <active-response>
    <disabled>no</disabled>
    <command>host-deny</command>
    <location>local</location>
  </active-response>
  
  <!-- Vulnerability Detection -->
  <vulnerability-detection>
    <enabled>yes</enabled>
  </vulnerability-detection>
</ossec_config>
```

### ۵.۲ Wazuh API Security

```bash
# Change default API credentials
curl -X PUT "https://localhost:55000/security/user/admin" \
  -H "Authorization: Bearer TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "password": "NEW_SECURE_PASSWORD"
  }'

# Enable API rate limiting
# Configure in /etc/wazuh-indexer/opensearch.yml
plugins.security.restapi.rate_limit.enabled: true
plugins.security.restapi.rate_limit.max_requests_per_second: 100
```

---

## ۶. Network Device Hardening

### ۶.۱ FortiGate Hardening

```
# Change default passwords
config system global
    set admintimeout 15
    set gui-recent-firewall-shown enable
    set hostname "FortiGate-Security"
end

# Enable HTTPS management
config system interface
    edit "wan1"
        set allowaccess ping https ssh
    next
end

# Configure admin access
config system global
    set admintimeout 15
    set admin-ssh-grace-time 120
    set admin-ssh-password-retry 3
end

# Enable security features
config antivirus settings
    set default-decider-action quarantine
end

# Enable IPS
config ips global
    set signature-db-preset security
    set engine-count 1
end
```

### ۶.۲ MikroTik Hardening

```bash
# Disable unnecessary services
/ip service set telnet disabled=yes
/ip service set ftp disabled=yes
/ip service set www disabled=yes
/ip service set api disabled=yes
/ip service set api-ssl disabled=yes

# Enable only SSH
/ip service set ssh disabled=no port=22

# Set SSH security
/ip ssh set always-allow-password-login=no strong-crypto=yes

# Enable firewall
/ip firewall filter add chain=input action=accept protocol=icmp limit=5/1s
/ip firewall filter add chain=input action=accept connection-state=established,related
/ip firewall filter add chain=input action=accept src-address=172.16.0.0/12 protocol=tcp dst-port=22
/ip firewall filter add chain=input action=log protocol=udp dst-port=514
/ip firewall filter add chain=input action=drop

# Disable unused interfaces
/interface ethernet set [find] disabled=yes comment="Unused"
```

### ۶.۳ Cisco Hardening

```bash
# Enable SSH
crypto key generate rsa modulus 4096
ip ssh version 2
ip ssh time-out 60
ip ssh authentication-retries 3

# Disable unused services
no ip http server
no ip http secure-server
no cdp run
no lldp run
no ip source-route
no service pad
no service tcp-small-servers
no service udp-small-servers

# Enable security features
service password-encryption
enable secret ENCRYPTED_PASSWORD
username admin secret ENCRYPTED_PASSWORD
login block-for 300 attempts 3 within 120

# Configure AAA
aaa new-model
aaa authentication login default local
aaa authorization exec default local

# Enable logging
logging buffered 64000
logging trap informational
logging host 85.133.250.183 transport udp port 514

# Enable SNMPv3
snmp-server group SECURITY v3 priv
snmp-server user admin SECURITY v3 auth sha AUTH_PASSWORD priv aes 256 PRIV_PASSWORD
```

---

## ✅ Security Checklist

### Pre-Deployment
- [ ] All default passwords changed
- [ ] Unnecessary services disabled
- [ ] Firewall configured (iptables/nftables)
- [ ] SSH hardened (key-only, no root login)
- [ ] File permissions set correctly
- [ ] Kernel parameters hardened
- [ ] Audit logging enabled
- [ ] AppArmor/SELinux enabled
- [ ] Automatic updates configured
- [ ] Backup system configured

### Wazuh Deployment
- [ ] Wazuh Manager installed and hardened
- [ ] API credentials changed
- [ ] Agent auth keys generated
- [ ] Custom rules deployed
- [ ] Active Response enabled
- [ ] Vulnerability Detection enabled
- [ ] CIS Benchmark rules enabled
- [ ] MITRE ATT&CK rules enabled
- [ ] Compliance monitoring enabled
- [ ] Alerting configured (Ntfy/Email)

### Network Integration
- [ ] FortiGate syslog forwarding configured
- [ ] Cisco syslog forwarding configured
- [ ] MikroTik syslog forwarding configured
- [ ] All agents connected and reporting
- [ ] Dashboard accessible and configured
- [ ] Alerting tested and working

### Ongoing Security
- [ ] Weekly vulnerability scans
- [ ] Monthly security audits
- [ ] Quarterly password rotation
- [ ] Annual penetration testing
- [ ] Regular log review
- [ ] Security policy updates
