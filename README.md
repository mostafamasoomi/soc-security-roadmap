# 🛡️ نقشه راه امنیت کامل شبکه
## Network Security Roadmap - FortiAnalyzer/Wazuh + Maximum Security

**تاریخ:** 2026-07-07
**وضعیت:** در حال اجرا

---

## 📋 فهرست مطالب

1. [تحلیل وضعیت فعلی](#۱-تحلیل-وضعیت-فعلی)
2. [FortiAnalyzer و جایگزین‌ها](#۲-fortianalyzer-و-جایگزین‌ها)
3. [نصب Wazuh Agent روی تمام سرورها](#۳-نصب-wazuh-agent)
4. [پیکربندی حداکثر امنیت](#۴-پیکربندی-حداکثر-امنیت)
5. [سیستم Alerting](#۵-سیستم-alerting)
6. [Forwarding لاگ FortiGate](#۶-forwarding-لاگ-fortigate)
7. [Vulnerability Scanning](#۷-vulnerability-scanning)
8. [مراحل اجرا](#۸-مراحل-اجرا)

---

## ۱. تحلیل وضعیت فعلی

### سرورها

| نام | IP | موقعیت | نقش | OS |
|-----|-----|--------|-----|-----|
| S1 | 38.60.157.146 | ایران | FreeLLMAPI, 9router | Linux |
| S2 | 91.107.157.214 | آلمان | admin-panel, sniproxy, VPN | Linux |
| S3 | 85.133.250.183 | ایران | Wazuh Manager, SOC Hub | Linux (Docker) |
| S4 | 172.16.1.57 | ایران | Hermes (محلی) | Linux |
| S5 | 89.169.55.129 | آلمان | Hermes + Workers | Linux |

### تجهیزات شبکه

| تجهیزات | مدل | نقش |
|---------|-----|-----|
| FortiGate | 100F | فایروال اصلی |
| Cisco | 3850X | Core Switch |
| MikroTik | - | Edge Router |

### Wazuh فعلی (S3)

```
Docker Containers: wazuh-manager, wazuh-indexer, wazuh-dashboard
API: https://localhost:55000
User: wazuh-wui / Admin@Wazuh2024!
Dashboard: http://85.133.250.183:2057
```

---

## ۲. FortiAnalyzer و جایگزین‌ها

### ۲.۱ چرا FortiAnalyzer مشکل‌ساز است؟

- **FortiAnalyzer** یک محصول تجاری Fortinet است
- نیاز به **لایسنس** جداگانه (هزینه سالانه بالا)
- فورتی‌گیت 100F لایسنس خودش را می‌خواهد
- برای محیط‌های کوچک/متوسط مقرون به صرفه نیست

### ۲.۲ جایگزین‌های پیشنهادی

#### ✅ گزینه ۱: Wazuh (توصیه شده ⭐⭐⭐⭐⭐)

**دلیل انتخاب:**
- قبلاً روی S3 نصب شده است
- **رایگان و Open Source**
- SIEM + XDR + Vulnerability Management در یک پلتفرم
- قابلیت دریافت لاگ از FortiGate (via Syslog/CEF)
- MITRE ATT&CK mapping داخلی
- Dashboard زیبا و حرفه‌ای
- پشتیبانی از CIS Benchmark
- Agent-based monitoring

**مزایا نسبت به FortiAnalyzer:**
| ویژگی | FortiAnalyzer | Wazuh |
|-------|---------------|-------|
| هزینه | لایسنس سالانه گران | رایگان |
| منبع | Closed Source | Open Source |
| MITRE ATT&CK | محدود | کامل |
| Compliance | PCI-DSS | PCI-DSS, GDPR, HIPAA, NIST |
| Agent | فقط FortiGate | هر OS |
| FortiGate Integration | بومی | Syslog/CEF |

#### گزینه ۲: ELK Stack (Elasticsearch + Logstash + Kibana)

- قدرتمند در جستجو و تحلیل لاگ
- اما نیاز به منابع سخت‌افزاری بالا
- پیچیده‌تر در پیکربندی

#### گزینه ۳: Graylog

- ساده‌تر از ELK
- مناسب برای Centralized Logging
- اما فاقد Agent-based Monitoring

### ۲.۳ نتیجه‌گیری

> **استفاده از Wazuh به عنوان جایگزین FortiAnalyzer**
>
> Wazuh همان قابلیت‌های FortiAnalyzer را دارد + امکانات بیشتر:
> - Host-based Intrusion Detection
> - File Integrity Monitoring
> - Rootkit Detection
> - Configuration Assessment
> - Vulnerability Detection
> - Incident Response

---

## ۳. نصب Wazuh Agent

### ۳.۱ فایل‌های نصب

| فایل | توضیح |
|------|-------|
| `install-wazuh-agents.sh` | اسکریپت نصب اصلی |
| `deploy-all.sh` | اسکریپت استقرار روی همه سرورها |
| `wazuh-agent-config/` | فایل‌های پیکربندی |
| `templates/ossec.conf` | الگوی پیکربندی agent |

### ۳.۲ مراحل نصب

```
مرحله ۱: اجرای install-wazuh-agents.sh روی هر سرور
مرحله ۲: پیکربندی agent به S3 (Manager)
مرحله ۳: فعال‌سازی Group Policy
مرحله ۴: تست اتصال
```

### ۳.۳ پورت‌های مورد نیاز

```
S3 (Manager):
  - TCP 1514: Agent communication (UDP/TCP)
  - TCP 1515: Agent enrollment
  - TCP 55000: API
  - TCP 2057: Dashboard

Agent → Manager:
  - TCP/UDP 1514 → 85.133.250.183:1514
```

---

## ۴. پیکربندی حداکثر امنیت

### ۴.۱ CIS Benchmark Rules

فایل: `wazuh-config/cis-benchmark-rules.xml`

**فعال‌سازی:**
- File Integrity Monitoring (FIM)
- System Inventory
- CIS Benchmark for Linux/Windows
- Configuration Assessment
- Hardening Rules

### ۴.۲ MITRE ATT&CK Detection

فایل: `wazuh-config/mitre-attack-rules.xml`

**covered Tactics:**
- Initial Access (TA0001)
- Execution (TA0002)
- Persistence (TA0003)
- Privilege Escalation (TA0004)
- Defense Evasion (TA0005)
- Credential Access (TA0006)
- Discovery (TA0007)
- Lateral Movement (TA0008)
- Collection (TA0009)
- Command and Control (TA0011)
- Exfiltration (TA0010)
- Impact (TA0040)

### ۴.۳ Compliance Monitoring

```
- PCI-DSS 3.2.1
- GDPR
- HIPAA
- NIST 800-53
- TSC (SOC2)
```

### ۴.۴ حداکثر امنیت agent

| قابلیت | توضیح |
|--------|-------|
| Syscheck | نظارت بر تغییرات فایل سیستمی |
| Rootcheck | تشخیص Rootkit |
| Active Response | پاسخ خودکار به تهدیدات |
| CIS-CAT | ارزیابی پیکربندی |
| Vulnerability Detection | شناسایی آسیب‌پذیری |
| Docker Listener | نظارت بر Docker |
| Command Monitoring | نظارت بر دستورات |
| Log Monitoring | نظارت بر لاگ‌ها |
| Audit Monitoring | نظارت بر Audit |
| OpenSCAP | ارزیابی امنیتی |

---

## ۵. سیستم Alerting

### ۵.۱ Ntfy (توصیه شده ⭐⭐⭐⭐⭐)

**دلیل انتخاب:**
- ساده و سبک
- Push notification به موبایل
- رایگان
- Self-hosted یا public

**پیکربندی:**
```json
{
  "ntfy": {
    "enabled": "yes",
    "url": "https://ntfy.sh/your-topic",
    "level": "warning",
    "alert_types": ["all"],
    "api_key": "",
    "send_log": "yes",
    "user": "",
    "password": ""
  }
}
```

### ۵.۲ Email Alerting

```json
{
  "email_alerts": {
    "enabled": "yes",
    "email_to": "admin@example.com",
    "smtp_server": "smtp.example.com",
    "smtp_port": 587,
    "smtp_auth": "yes",
    "smtp_user": "alerts@example.com",
    "smtp_password": "password",
    "tls": "yes",
    "level": "12"
  }
}
```

### ۵.۳ Slack Alerting

```json
{
  "slack": {
    "enabled": "yes",
    "url": "https://hooks.slack.com/services/xxx",
    "alert_types": ["all"],
    "level": "12"
  }
}
```

---

## ۶. Forwarding لاگ FortiGate به Wazuh

### ۶.۱ پیکربندی FortiGate

```
config log syslogd setting
    set status enable
    set server "85.133.250.183"
    set port 514
    set format cef
    set mode udp
    set source-ip "172.16.1.1"
    set interface "wan1"
end
```

### ۶.۲ پیکربندی Wazuh Manager

فایل: `wazuh-config/fortigate-forwarding.xml`

```xml
<localfile>
  <log_format>syslog</log_format>
  <location>/var/log/fortigate/fortigate.log</location>
</localfile>

<!-- یا از طریق syslog -->
<remote>
  <connection>syslog</connection>
  <port>514</port>
  <protocol>udp</protocol>
  <allowed-ips>172.16.0.0/16</allowed-ips>
</remote>
```

### ۶.۳ Ruleهای FortiGate

فایل: `wazuh-config/fortigate-rules.xml`

---

## ۷. Vulnerability Scanning

### ۷.۱ Wazuh Vulnerability Detection

```xml
<vulnerability-detection>
  <enabled>yes</enabled>
  <indexer>
    <enabled>yes</enabled>
    <host>https://localhost:9200</host>
    <port>9200</port>
    <user>admin</user>
    <password>admin</password>
    <ssl>
      <certificate_authorities>
        <ca>/etc/wazuh-indexer/certs/root-ca.pem</ca>
      </certificate_authorities>
      <certificate>/etc/wazuh-indexer/certs/admin.pem</certificate>
      <key>/etc/wazuh-indexer/certs/admin-key.pem</key>
    </ssl>
  </indexer>
</vulnerability-detection>
```

### ۷.۲ OpenSCAP Integration

```xml
<wodle name="command">
  <disabled>no</disabled>
  <tag>openscap</tag>
  <command>oscap xccdf eval --results /tmp/openscap-results.xml --report /tmp/openscap-report.html /usr/share/xml/scap/ssg/content/ssg-centos7-ds.xml</command>
  <interval>1d</interval>
  <ignore_output>yes</ignore_output>
  <run_on_start>yes</run_on_start>
  <timeout>1800</timeout>
</wodle>
```

---

## ۸. مراحل اجرا

### Phase 1: زیرساخت (هفته ۱)
- [ ] ۱.۱ پیکربندی Wazuh Manager روی S3
- [ ] ۱.۲ ایجاد Agent Groups
- [ ] ۱.۳ آماده‌سازی اسکریپت‌های نصب

### Phase 2: استقرار Agent (هفته ۲)
- [ ] ۲.۱ نصب Agent روی S1 (38.60.157.146)
- [ ] ۲.۲ نصب Agent روی S2 (91.107.157.214)
- [ ] ۲.۳ نصب Agent روی S3 (خود Wazuh Manager)
- [ ] ۲.۴ نصب Agent روی S5 (89.169.55.129)
- [ ] ۲.۵ تست اتصال تمام Agentها

### Phase 3: پیکربندی امنیتی (هفته ۳)
- [ ] ۳.۱ فعال‌سازی CIS Benchmark
- [ ] ۳.۲ فعال‌سازی MITRE ATT&CK rules
- [ ] ۳.۳ فعال‌سازی File Integrity Monitoring
- [ ] ۳.۴ فعال‌سازی Rootkit Detection
- [ ] ۳.۵ فعال‌سازی Vulnerability Detection
- [ ] ۳.۶ فعال‌سازی Active Response

### Phase 4: Integration (هفته ۴)
- [ ] ۴.۱ Forwarding لاگ FortiGate
- [ ] ۴.۲ Forwarding لاگ Cisco
- [ ] ۴.۳ Forwarding لاگ MikroTik
- [ ] ۴.۴ پیکربندی Alerting (Ntfy/Email)

### Phase 5: Compliance & Monitoring (هفته ۵)
- [ ] ۵.۱ فعال‌سازی PCI-DSS rules
- [ ] ۵.۲ فعال‌سازی GDPR rules
- [ ] ۵.۳ پیکربندی Dashboards
- [ ] ۵.۴ آموزش تیم SOC

---

## 📁 ساختار فایل‌ها

```
/root/network-security-roadmap/
├── README.md                          # این فایل
├── deploy-all.sh                      # اسکریپت استقرار کلی
├── install-wazuh-agents.sh            # اسکریپت نصب Agent
├── fortigate-forwarding.sh            # پیکربندی Forwarding
├── setup-alerting.sh                  # پیکربندی Alerting
├── wazuh-config/
│   ├── ossec.conf.base                # پیکربندی پایه
│   ├── mitre-attack-rules.xml         # Ruleهای MITRE ATT&CK
│   ├── fortigate-rules.xml            # Ruleهای FortiGate
│   ├── cis-benchmark.xml              # CIS Benchmark rules
│   ├── compliance-rules.xml           # Compliance rules
│   ├── active-response.xml            # Active Response
│   └── vulnerability-detection.xml    # Vulnerability Detection
└── docs/
    ├── agent-installation-guide.md    # راهنمای نصب Agent
    ├── fortigate-setup.md             # راهنمای FortiGate
    └── security-hardening.md          # راهنمای Hardening
```

---

## 🔒 خلاصه حداکثر امنیت

| لایه | ابزار | وضعیت |
|------|-------|-------|
| فایروال | FortiGate 100F | ✅ موجود |
| SIEM/XDR | Wazuh | ✅ نصب روی S3 |
| Agent Monitoring | Wazuh Agent | 🔲 نیاز به نصب |
| Vulnerability Scan | Wazuh + OpenSCAP | 🔲 نیاز به پیکربندی |
| CIS Benchmark | Wazuh CISCAT | 🔲 نیاز به فعال‌سازی |
| MITRE ATT&CK | Wazuh Rules | 🔲 نیاز به فعال‌سازی |
| Alerting | Ntfy + Email | 🔲 نیاز به پیکربندی |
| Log Forwarding | Syslog | 🔲 نیاز به پیکربندی |
| Compliance | PCI-DSS, GDPR | 🔲 نیاز به فعال‌سازی |
