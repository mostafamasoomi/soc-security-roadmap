# 📋 راهنمای نصب Wazuh Agent
## Wazuh Agent Installation Guide

**Version:** 1.0  
**Date:** 2026-07-07

---

## فهرست مطالب

1. [پیش‌نیازها](#۱-پیش‌نیازها)
2. [روش ۱: اسکریپت خودکار](#۲-روش-۱-اسکریپت-خودکار)
3. [روش ۲: نصب دستی](#۳-روش-۲-نصب-دستی)
4. [پیکربندی Agent](#۴-پیکربندی-agent)
5. [تست و اعتبارسنجی](#۵-تست-و-اعتبارسنجی)
6. [عیب‌یابی](#۶-عیب‌یابی)

---

## ۱. پیش‌نیازها

### سرورهای هدف

| نام | IP | OS | پورت SSH | رمز عبور |
|-----|-----|-----|----------|----------|
| S1 | 38.60.157.146 | Linux | 22022 | Itsg@2019 |
| S2 | 91.107.157.214 | Linux | 22022 | 6dfsxz8i4q9mr2sdt8o0 |
| S3 | 85.133.250.183 | Linux (Docker) | 22022 | $7eWc#2FoTEk |
| S5 | 89.169.55.129 | Linux | 22022 | Itsg@2019 |

### Wazuh Manager

```
IP: 85.133.250.183 (S3)
Agent Port: 1514/tcp
Registration Port: 1515/tcp
API Port: 55000/tcp
Dashboard: http://85.133.250.183:2057
```

### نیازمندی‌های سیستم

| منبع | حداقل | توصیه‌شده |
|------|-------|-----------|
| RAM | 256MB | 512MB |
| Disk | 1GB | 2GB |
| CPU | 1 core | 2 cores |
| Network | 1 Mbps | 10 Mbps |

---

## ۲. روش ۱: اسکریپت خودکار (توصیه‌شده ⭐)

### ۲.۱ اجرای استقرار کلی

```bash
# از S4 (Hermes) اجرا کنید:
cd /root/network-security-roadmap
chmod +x deploy-all.sh
./deploy-all.sh
```

### ۲.۲ نصب روی یک سرور خاص

```bash
# SSH به سرور مورد نظر
ssh -p 22022 root@38.60.157.146

# دانلود و اجرای اسکریپت نصب
wget -qO- https://packages.wazuh.com/key/GPG-KEY-WAZUH | apt-key add -
echo "deb https://packages.wazuh.com/4.x/apt/ stable main" > /etc/apt/sources.list.d/wazuh.list
apt update && apt install -y wazuh-agent

# یا از اسکریپت محلی:
curl -sO http://85.133.250.183:2057/install-wazuh-agents.sh
chmod +x install-wazuh-agents.sh
./install-wazuh-agents.sh -m 85.133.250.183
```

---

## ۳. روش ۲: نصب دستی

### ۳.۱ Ubuntu/Debian

```bash
# اضافه کردن Wazuh repository
curl -s https://packages.wazuh.com/key/GPG-KEY-WAZUH | gpg --no-default-keyring --keyring gnupg-ring:/usr/share/keyrings/wazuh.gpg --import
chmod 644 /usr/share/keyrings/wazuh.gpg

echo "deb [signed-by=/usr/share/keyrings/wazuh.gpg] https://packages.wazuh.com/4.x/apt/ stable main" > /etc/apt/sources.list.d/wazuh.list

# نصب Agent
apt update
apt install -y wazuh-agent
```

### ۳.۲ RHEL/CentOS

```bash
# اضافه کردن Wazuh repository
rpm --import https://packages.wazuh.com/key/GPG-KEY-WAZUH

cat > /etc/yum.repos.d/wazuh.repo << EOF
[wazuh]
gpgcheck=1
gpgkey=https://packages.wazuh.com/key/GPG-KEY-WAZUH
enabled=1
name=stable-\$basearch
baseurl=https://packages.wazuh.com/4.x/yum/
protect=1
EOF

# نصب Agent
yum install -y wazuh-agent
```

### ۳.۳ رجیستر Agent

```bash
# روش ۱: با کلید احراز هویت
/var/ossec/bin/agent-auth -m 85.133.250.183 -P YOUR_AUTH_KEY -A $(hostname) -I

# روش ۲: خودکار (اگر Manager اجازه دهد)
/var/ossec/bin/agent-auth -m 85.133.250.183 -A $(hostname) -I
```

---

## ۴. پیکربندی Agent

### ۴.۱ فایل پیکربندی اصلی

فایل: `/var/ossec/etc/ossec.conf`

```xml
<ossec_config>
  <client>
    <server>
      <address>85.133.250.183</address>
      <port>1514</port>
      <protocol>tcp</protocol>
    </server>
    <auto_restart>yes</auto_restart>
    <notify_time>10</notify_time>
    <time-reconnect>60</time-reconnect>
  </client>

  <!-- File Integrity Monitoring -->
  <syscheck>
    <disabled>no</disabled>
    <frequency>43200</frequency>
    <scan_on_start>yes</scan_on_start>
    <directories check_all="yes" reported="yes" realtime="yes">/etc,/usr/bin,/usr/sbin</directories>
    <directories check_all="yes" reported="yes">/bin,/sbin</directories>
    <directories check_all="yes" reported="yes" realtime="yes">/root/.ssh</directories>
    <directories check_all="yes" reported="yes" realtime="yes">/home</directories>
  </syscheck>

  <!-- Rootcheck -->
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

  <!-- System Inventory -->
  <wodle name="syscollector">
    <disabled>no</disabled>
    <interval>1h</interval>
    <scan_all>yes</scan_all>
    <hardware>yes</hardware>
    <os>yes</os>
    <network>yes</network>
    <packages>yes</packages>
    <ports>yes</ports>
    <processes>yes</processes>
  </wodle>

  <!-- Log Monitoring -->
  <localfile>
    <log_format>syslog</log_format>
    <location>/var/log/syslog</location>
  </localfile>

  <localfile>
    <log_format>syslog</log_format>
    <location>/var/log/auth.log</location>
  </localfile>

  <localfile>
    <log_format>audit</log_format>
    <location>/var/log/audit/audit.log</location>
  </localfile>

  <!-- Command Monitoring -->
  <localfile>
    <log_format>full_command</log_format>
    <command>df -P</command>
    <frequency>360</frequency>
  </localfile>

  <localfile>
    <log_format>full_command</log_format>
    <command>netstat -tlnp</command>
    <frequency>360</frequency>
  </localfile>

</ossec_config>
```

### ۴.۲ شروع سرویس

```bash
# فعال‌سازی خودکار
systemctl enable wazuh-agent

# شروع سرویس
systemctl start wazuh-agent

# بررسی وضعیت
systemctl status wazuh-agent
```

---

## ۵. تست و اعتبارسنجی

### ۵.۱ بررسی وضعیت Agent

```bash
# روی Agent
/var/ossec/bin/agent_control -i

# روی Manager
/var/ossec/bin/agent_control -l  # لیست تمام agentها
/var/ossec/bin/agent_control -i <agent_id>  # اطلاعات agent
```

### ۵.۲ تست اتصال

```bash
# تست اتصال به Manager
nc -zv 85.133.250.183 1514
nc -zv 85.133.250.183 1515

# بررسی لاگ Agent
tail -f /var/ossec/logs/ossec.log
```

### ۵.۳ تست از Dashboard

1. مرورگر را باز کنید: http://85.133.250.183:2057
2. وارد شوید: wazuh-wui / Admin@Wazuh2024!
3. به بخش Agents بروید
4. مطمئن شوید تمام agentها Connected هستند

### ۵.۴ تست Active Response

```bash
# روی Agent: ایجاد فایل مشکوک برای تست
touch /tmp/test-malware-file

# بررسی در Dashboard
# باید alert برای فایل جدید ایجاد شود
```

---

## ۶. عیب‌یابی

### ۶.۱ مشکل رایج

#### Agent متصل نیست

```bash
# بررسی لاگ
tail -50 /var/ossec/logs/ossec.log | grep -i error

# بررسی اتصال شبکه
ping 85.133.250.183
nc -zv 85.133.250.183 1514

# بررسی فایروال
iptables -L -n | grep 1514

# ریستارت Agent
systemctl restart wazuh-agent
```

#### Agent رجیستر نمی‌شود

```bash
# بررسی پورت enrollment
nc -zv 85.133.250.183 1515

# ریجستر مجدد
/var/ossec/bin/agent-auth -m 85.133.250.183 -A $(hostname)

# بررسی کلید احراز هویت
cat /var/ossec/etc/client.keys
```

#### CPU بالا

```bash
# بررسی مصرف CPU
top -u ossec

# کاهش فرکانس scan
# در ossec.conf:
# <frequency>86400</frequency>  (هر 24 ساعت)
```

#### Disk بالا

```bash
# پاک کردن لاگ‌های قدیمی
find /var/ossec/logs -name "*.log.*" -mtime +30 -delete

# تنظیم log rotation
cat > /etc/logrotate.d/wazuh << 'EOF'
/var/ossec/logs/*.log {
    daily
    rotate 7
    compress
    delaycompress
    missingok
    notifempty
    create 0640 ossec ossec
}
EOF
```

### ۶.۲ دستورات مفید

```bash
# اطلاعات Agent
/var/ossec/bin/agent_control -i

# لیست Agentها
/var/ossec/bin/agent_control -l

# ریستارت Agent
/var/ossec/bin/agent_control -R <agent_id>

# حذف Agent
/var/ossec/bin/manage_agents -d <agent_key>

# بررسی لاگ realtime
tail -f /var/ossec/logs/ossec.log

# جستجو در لاگ‌ها
grep -i error /var/ossec/logs/ossec.log
grep -i warning /var/ossec/logs/ossec.log
grep -i critical /var/ossec/logs/alerts/alerts.log
```

---

## 📝 نکات مهم

1. **همیشه از key-based authentication استفاده کنید**
2. **هرگز رمز عبور در فایل‌ها ذخیره نکنید**
3. **لاگ‌ها را مرتب بررسی کنید**
4. **Agent را به‌روز نگه دارید**
5. **Ruleهای سفارشی را تست کنید**
6. **Backup از ossec.conf بگیرید**
