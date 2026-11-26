# File-Integrity Verification Report (Project No. 14)

**Program:** HCL Career Shaper — Cyber Analyst  
**Project:** 14. File-Integrity Verification  
**Utility Used:** Windows PowerShell `Get-FileHash` (SHA-256) via `scripts/file_integrity_check.ps1`  

---

## 1. Objective
Use an existing cryptographic hashing utility to record baseline file hashes for a set of selected lab files, re-compute hashes after lab activity, detect any modifications or additions, and document whether each change was expected or unexpected.

---

## 2. Scope & Lab Environment
Selected files inside `lab_files/`:

| File | Purpose |
| :--- | :--- |
| `app_config.json` | Lab application configuration settings |
| `firewall_rules.conf` | Authorized host firewall policy |
| `users.csv` | Authorized user & role inventory |
| `health_check.bat` | Routine diagnostic batch script |

---

## 3. Methodology
1. **Baseline Capture:** Recorded SHA-256 hashes of all clean files in `lab_files/` to `output/baseline_hashes.csv` using `Get-FileHash -Algorithm SHA256`.
2. **Controlled Lab Activity:** Simulated both an approved maintenance change and unauthorized tampering using `scripts/simulate_changes.ps1`.
3. **Integrity Verification:** Re-hashed `lab_files/` and compared current SHA-256 digests against `output/baseline_hashes.csv`, generating `output/verification_report.csv` and `output/verification_log.txt`.

---

## 4. Verification Findings & Change Classification

Verification run recorded at **`2026-11-26T12:06:50Z`** (`output/verification_report.csv` and `output/verification_log.txt`):

| File | Status | Baseline SHA-256 | Current SHA-256 | Expected? | Classification & Justification |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `firewall_rules.conf` | `UNCHANGED` | `189DEC91496970D4BE4195FFC3E46F5109F9358B5EBE8A3212AC2AE1D9ADA727` | `189DEC91496970D4BE4195FFC3E46F5109F9358B5EBE8A3212AC2AE1D9ADA727` | N/A | Normal — SHA-256 hash matches baseline; no firewall policy changes scheduled. |
| `health_check.bat` | `UNCHANGED` | `605364A35A05A94547336BF6653632D1045CA60CCFF53DBC1701C5DE76896164` | `605364A35A05A94547336BF6653632D1045CA60CCFF53DBC1701C5DE76896164` | N/A | Normal — Diagnostic script remains intact. |
| `app_config.json` | `MODIFIED` | `364A4C17785F712514426A64F89D3097A63F99931D65513F9F7C1EC034C353E6` | `1F286E92A1E43D2C8FB4E91BA89F18A29DF8AF40198390F4F404814E8B35543B` | **Yes (Expected)** | `version` updated `1.0.0` → `1.0.1` and `log_level` updated `INFO` → `WARN` during planned maintenance; re-baseline required after verification. |
| `users.csv` | `MODIFIED` | `C087B3B100C66E575CEBB7DA463D47CBD7D4A825F81DC114BACA0F20CC669A1F` | `87A9E52DCA1EE4F4FE6D5CA94BA01DF856F6B971218178C2B3011D138C0DEBFF` | **No (Unexpected)** | Unauthorized entry `rogue_admin,admin,active` added; potential privilege escalation indicator — investigate and revert immediately. |
| `unauthorized_script.ps1` | `NEW_UNEXPECTED` | `N/A` | `A3EA2DD5782F35F1C174ABA89E6B534F3699AD5A637207FDDB6E3358BB1539D5` | **No (Unexpected)** | Unapproved PowerShell script placed in `lab_files/`; not covered by any change request — quarantine and inspect source. |

---

## 5. Remediation & Recommendations
1. **Immediate Containment:** Revert `users.csv` to its authorized state, remove `unauthorized_script.ps1`, and audit system login/process logs to identify how the file was created.
2. **Update Approved Baseline:** After confirming `app_config.json` changes match the approved maintenance window, regenerate `output/baseline_hashes.csv`.
3. **Restrict Permissions:** Apply least-privilege NTFS permissions on configuration and user-list files so non-administrative accounts cannot modify them.
4. **Automate Monitoring:** Schedule `file_integrity_check.ps1 -Mode verify` via Windows Task Scheduler (or a SIEM/FIM agent) to alert on unexpected hash mismatches.
