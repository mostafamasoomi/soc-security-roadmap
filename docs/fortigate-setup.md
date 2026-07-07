# 🔥 راهنمای پیکربندی FortiGate → Wazuh
## FortiGate Integration Guide

**Version:** 1.0  
**Date:** 2026-07-07

---

## فهرست مطالب

1. [معرفی](#۱-معرفی)
2. [پیکربندی FortiGate](#۲-پیکربندی-fortigate)
3. [پیکربندی Wazuh Manager](#۳-پیکربندی-wazuh-manager)
4. [Ruleهای سفارشی](#۴-ruleهای-سفارشی)
5. [تست و اعتبارسنجی](#۵-تست-و-اعتبارسنجی)
6. [Dashboard](#۶-dashboard)

---

## ۱. معرفی

### چرا FortiGate → Wazuh؟

- **FortiAnalyzer** نیاز به لایسنس دارد (گران‌قیمت)
- **Wazuh** رایگان و Open Source است
- Wazuh قابلیت‌های SIEM + XDR + Vulnerability Management دارد
- ادغام FortiGate با Wazuh امکانات زیر را فراهم می‌کند:
  - تحلیل ترافیک شبکه
  - شناسایی تهدیدات
  - Compliance Monitoring
  - Alerting خودکار
  - Vulnerability Detection

### معماری

```
FortiGate 100F ──(Syslog/CEF)──► Wazuh Manager (S3) ──► Dashboard
     │                                │
     │                                ├──► Alerting (Ntfy/Email)
     │                                ├──► Active Response
     │                                └──► Vulnerability Detection
     │
     ├──► Traffic Logs
     ├──► IPS/IDS Events
     ├──► Virus/Malware Detections
     ├──► Web Filter Events
     ├──► VPN Logs
     └──► System Events
```

---

## ۲. پیکربندی FortiGate

### ۲.۱ فعال‌سازی Syslog

```bash
# SSH به FortiGate
ssh admin@172.16.1.1

# پیکربندی syslog
config log syslogd setting
    set status enable
    set server "85.133.250.183"
    set port 514
    set source-ip "172.16.1.1"
    set mode udp
    set format cef
    set interface "wan1"
    set localid "fortigate-wazuh"
    set max-log-length 2048
    set facility local0
    set severity information
end
```

### ۲.۲ پیکربندی Filter

```bash
# تنظیم فیلتر برای ارسال لاگ‌ها
config log syslogd filter
    set severity information
    set forward-traffic enable
    set local-traffic enable
    set multicast-traffic enable
    set sniffer-traffic enable
    set anomaly enable
    set vpn enable
    set ssh enable
    set ssl-login enable
    set disk-usage enable
    set firewall-address enable
    set center-station enable
    set cifs-enable enable
    set deleted-event-log enable
    set function enable
    set virtual-patch enable
    set tunnel-acct enable
    set tunnel-user enable
    set tunnel-incoming-bytes enable
    set tunnel-outgoing-bytes enable
    set tunnel-incoming-packets enable
    set tunnel-outgoing-packets enable
end
```

### ۲.۳ فعال‌سازی لاگ برای همه Policyها

```bash
config log policy list
    set global-policy enable
end
```

### ۲.۴ پیکربندی IPS Logging

```bash
config log ips setting
    set status enable
    set packet-log-history enable
    set packet-log-protocol http
    set packet-log-protocol https
    set packet-log-protocol smtp
    set packet-log-protocol ftp
    set packet-log-protocol ssh
    set packet-log-protocol dns
end
```

### ۲.۵ پیکربندی Application Control Logging

```bash
config log app-ctrl setting
    set status enable
    set local-traffic enable
    set extended-logging enable
    set custom-service enable
    set mem-limit 1024
end
```

### ۲.۶ پیکربندی Web Filter Logging

```bash
config log webfilter setting
    set status enable
    set local-traffic enable
    set extended-logging enable
    set url-filter-results enable
    set content-type enable
    set username enable
    set forward-server enable
    set profile-mode enable
    set profile-name enable
end
```

### ۲.۷ پیکربندی SSL VPN Logging

```bash
config log sslvpn setting
    set status enable
    set login-success-log enable
    set login-failure-log enable
    set logout-log enable
    set session-add-log enable
    set session-delete-log enable
    set session-timeout-log enable
    set session-error-log enable
    set tunnel-down-log enable
    set tunnel-up-log enable
    set tunnel-stats-log enable
    set tunnel-stats-interval 300
end
```

---

## ۳. پیکربندی Wazuh Manager

### ۳.۱ فعال‌سازی Remote Syslog Receiver

در فایل `/var/ossec/etc/ossec.conf`:

```xml
<ossec_config>
  <!-- Syslog Receiver -->
  <remote>
    <connection>syslog</connection>
    <port>514</port>
    <protocol>udp</protocol>
    <allowed-ips>172.16.0.0/12</allowed-ips>
    <allowed-ips>10.0.0.0/8</allowed-ips>
    <allowed-ips>192.168.0.0/16</allowed-ips>
    <local_ip>0.0.0.0</local_ip>
    <queue_size>131072</queue_size>
  </remote>
</ossec_config>
```

### ۳.۲ Ruleهای FortiGate

فایل: `/var/ossec/etc/rules/fortigate-rules.xml`

```xml
<group name="fortigate,firewall,">
  
  <!-- FortiGate syslog message -->
  <rule id="800100" level="5">
    <if_sid>18101</if_sid>
    <field name="program">fortigate|FortiGate</field>
    <description>FortiGate: Log received from FortiGate firewall</description>
    <group>fortigate,syslog,</group>
  </rule>
  
  <!-- Traffic Denied -->
  <rule id="800201" level="5">
    <if_sid>800100</if_sid>
    <field name="action">deny|denied|blocked</field>
    <description>FortiGate Traffic: Connection denied - $srcip → $dstip:$dstport</description>
    <group>fortigate,traffic,firewall,</group>
  </rule>
  
  <!-- IPS Alert -->
  <rule id="800300" level="12">
    <if_sid>800100</if_sid>
    <field name="type">ips|ids</field>
    <description>FortiGate IPS: Intrusion detected from $srcip</description>
    <mitre>
      <id>T1190</id>
    </mitre>
    <group>fortigate,ips,attack,</group>
  </rule>
  
  <!-- Virus Detected -->
  <rule id="800301" level="15">
    <if_sid>800100</if_sid>
    <field name="type">virus|malware|av</field>
    <description>FortiGate AV: Malware detected from $srcip</description>
    <mitre>
      <id>T1204</id>
    </mitre>
    <group>fortigate,virus,malware,</group>
  </rule>
  
  <!-- Login Failure -->
  <rule id="800306" level="10">
    <if_sid>800100</if_sid>
    <field name="type">login|event</field>
    <field name="action">failure|failed|denied</field>
    <description>FortiGate Event: Failed login attempt from $srcip</description>
    <mitre>
      <id>T1110</id>
    </mitre>
    <group>fortigate,event,authentication,brute_force,</group>
  </rule>
  
</group>
```

### ۳.۳ فایروال برای Syslog

```bash
# اجازه syslog از FortiGate
iptables -A INPUT -p udp --dport 514 -s 172.16.0.0/12 -j ACCEPT
iptables -A INPUT -p udp --dport 514 -s 10.0.0.0/8 -j ACCEPT
iptables -A INPUT -p tcp --dport 514 -s 172.16.0.0/12 -j ACCEPT

# ذخیره قوانین
iptables-save > /etc/iptables/rules.v4
```

---

## ۴. Ruleهای سفارشی

### ۴.۱ MITRE ATT&CK Mapping

| FortiGate Event | MITRE Tactic | Technique |
|----------------|-------------|-----------|
| IPS Alert | Initial Access | T1190 |
| Virus Detection | Execution | T1204 |
| Port Scan | Discovery | T1046 |
| Brute Force | Credential Access | T1110 |
| DDoS | Impact | T1499 |
| SQL Injection | Initial Access | T1190 |

### ۴.۲ Compliance Rules

| FortiGate Event | Compliance |
|----------------|------------|
| Config Change | PCI-DSS 1.1 |
| Login Failure | PCI-DSS 8.2 |
| Malware Detection | PCI-DSS 5.1 |
| Traffic Denied | PCI-DSS 1.1 |

---

## ۵. تست و اعتبارسنجی

### ۵.۱ تست اتصال Syslog

```bash
# روی Wazuh Manager
nc -ul 514  # گوش دادن به syslog

# روی FortiGate
execute log display
```

### ۵.۲ بررسی لاگ‌ها

```bash
# بررسی syslog در Wazuh
tail -f /var/log/fortigate/fortigate.log

# بررسی alertها
tail -f /var/ossec/logs/alerts/alerts.log | grep fortigate
```

### ۵.۳ تست از Dashboard

1. مرورگر: http://85.133.250.183:2057
2. وارد شوید
3. به بخش Security Events بروید
4. فیلتر: `rule.groups: "fortigate"`
5. مطمئن شوید لاگ‌های FortiGate نمایش داده می‌شوند

### ۵.۴ تست Ruleها

```bash
# ایجاد ترافیک تست
# از یک سرور خارجی:
nmap -sV 38.60.157.146

# بررسی alert
curl -s -k -u wazuh-wui:Admin@Wazuh2024! \
    "https://localhost:55000/alerts?rule.groups=fortigate&limit=10"
```

---

## ۶. Dashboard

### ۶.۱ Kibana Queries

#### تمام رویدادهای FortiGate
```
rule.groups: "fortigate"
```

#### ترافیک مسدود شده
```
data.type: "traffic" AND data.action: ("deny" OR "drop")
```

#### تشخیص بدافزار
```
rule.groups: "fortigate,virus,malware"
```

#### فعالیت VPN
```
rule.groups: "fortigate,vpn"
```

#### رویدادهای با شدت بالا
```
rule.id >= 800300 AND rule.level >= 12
```

### ۶.۲ Dashboard سفارشی

```json
{
  "title": "FortiGate Security Overview",
  "description": "Overview of FortiGate security events",
  "panels": [
    {
      "title": "Blocked Connections",
      "query": "data.type: \"traffic\" AND data.action: (\"deny\" OR \"drop\")"
    },
    {
      "title": "IPS Alerts",
      "query": "rule.groups: \"fortigate,ips\""
    },
    {
      "title": "Malware Detections",
      "query": "rule.groups: \"fortigate,virus\""
    },
    {
      "title": "VPN Activity",
      "query": "rule.groups: \"fortigate,vpn\""
    }
  ]
}
```

---

## 📝 نکات مهم

1. **Syslog port 514 را در فایروال باز کنید**
2. **Format را روی CEF تنظیم کنید**
3. **Ruleها را مرتب به‌روز کنید**
4. **Alertها را مرتب بررسی کنید**
5. **Backup از پیکربندی FortiGate بگیرید**
6. **تغییرات را مستند کنید**
