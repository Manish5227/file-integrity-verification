# File-Integrity Verification (HCL Career Shaper — Project No. 14)

**Task:** Use an existing file-integrity or hashing utility to record and compare hashes of selected lab files. Document any changes and explain whether they were expected.

This project uses Windows PowerShell's built-in **`Get-FileHash` (SHA-256)** utility to establish a cryptographic baseline for lab files, detect modifications, missing files, and unexpected additions, and document expected vs. unexpected changes.

---

## Repository Structure

```text
file-integrity-verification/
├── lab_files/                  # Sample lab configuration, policy, user, and script files
│   ├── app_config.json
│   ├── firewall_rules.conf
│   ├── health_check.bat
│   └── users.csv
├── scripts/
│   ├── file_integrity_check.ps1 # Baseline & verification script using Get-FileHash (SHA-256)
│   └── simulate_changes.ps1     # Simulates expected & unexpected changes (with -Reset option)
├── output/                     # Generated baseline CSV, verification CSV, and log file
├── report/
│   └── Integrity_Report.md     # Full security analysis & expected/unexpected change report
└── screenshots/                # Execution screenshots for submission
```

---

## How to Run (Windows PowerShell)

Open PowerShell inside the project root (`D:\file-integrity-verification`) and run:

### 1. Record the Baseline Hashes
```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\file_integrity_check.ps1 -Mode baseline
```
This computes SHA-256 hashes for all files in `lab_files/` and saves them to `output/baseline_hashes.csv`.

*(Equivalent single-file built-in commands: `Get-FileHash .\lab_files\app_config.json -Algorithm SHA256` or `certutil -hashfile .\lab_files\app_config.json SHA256`.)*

### 2. Simulate Lab Changes (1 Expected + 2 Unexpected)
```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\simulate_changes.ps1
```

### 3. Verify Integrity Against Baseline
```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\file_integrity_check.ps1 -Mode verify
```
This compares current SHA-256 hashes against `output/baseline_hashes.csv`, prints color-coded findings (`UNCHANGED`, `MODIFIED`, `MISSING`, `NEW_UNEXPECTED`), and writes:
- `output/verification_report.csv`
- `output/verification_log.txt`

### 4. (Optional) Reset Lab Files to Clean State
```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\simulate_changes.ps1 -Reset
```

---

## Summary of Documented Findings

See [report/Integrity_Report.md](report/Integrity_Report.md) for the complete analysis.

| File | Status | Expected? | Summary |
| :--- | :--- | :--- | :--- |
| `firewall_rules.conf` | `UNCHANGED` | N/A | Hash matches baseline |
| `health_check.bat` | `UNCHANGED` | N/A | Hash matches baseline |
| `app_config.json` | `MODIFIED` | **Yes** | Planned version & log-level configuration update |
| `users.csv` | `MODIFIED` | **No** | Unauthorized `rogue_admin` entry detected |
| `unauthorized_script.ps1` | `NEW_UNEXPECTED` | **No** | Unapproved script added to lab folder |
