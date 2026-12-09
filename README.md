# ps-backup-verify

![PowerShell](https://img.shields.io/badge/PowerShell-5.1%20%7C%207%2B-5391FE?logo=powershell&logoColor=white)
![NIS-2](https://img.shields.io/badge/NIS--2-Art.%2021(2)(c)%20Backup-0ea5e9)
![Security](https://img.shields.io/badge/Integrity-SHA--256%20Verified-10b981)
![License](https://img.shields.io/badge/License-MIT-22c55e)

Ein leichtgewichtiges **PowerShell-Werkzeug für Datensicherung & Wiederherstellungstests** – orientiert an der **3-2-1-Regel**, dem **BSI-Standard 200-4 (BCM)**, dem IT-Grundschutz-Baustein **`CON.3` (Datensicherungskonzept)** sowie **NIS-2 Art. 21 Abs. 2 lit. c**.

> *„Eine ungetestete Datensicherung ist keine Datensicherung.“* – Ich habe dieses Skript gebaut, weil Verlässlichkeit und **Integrität** im Notfall entscheidend sind: Es erstellt nicht nur Archive, sondern verifiziert jede einzelne Datei über **SHA-256-Integritätsprüfungen** in einem automatisierten **Wiederherstellungstest** und bereinigt veraltete Sicherungen nach der definierten **Aufbewahrungsfrist**.

---

## Funktionen

* **Automatisierte ZIP-Sicherung:** Erstellt zeitgestempelte Archive (`Backup_<Quelle>_yyyyMMdd_HHmmss.zip`).
* **SHA-256-Prüfsummenverzeichnis:** Berechnet für das Archiv sowie jede enthaltene Datei den SHA-256-Prüfwert (`.sha256.json`).
* **Echter Wiederherstellungstest (`-VerifyRestore`):** Entpackt die erstellte Datensicherung testweise in ein temporäres Verzeichnis, vergleicht alle SHA-256-Prüfwerte mit dem Original und räumt das temporäre Verzeichnis anschließend sauber wieder auf.
* **Aufbewahrungsfrist (`-RetentionDays`):** Entfernt automatisch veraltete Datensicherungen nach Ablauf der eingestellten Aufbewahrungsfrist.
* **`-WhatIf`-Unterstützung (`SupportsShouldProcess`):** Sichere Simulation vor dem eigentlichen Einsatz.

---

## Ablauf

```mermaid
flowchart LR
    A["Quellordner"] --> B["SHA-256 Prüfwerte<br/>berechnen"]
    B --> C["ZIP-Archiv &<br/>Prüfsummen erstellen"]
    C --> D["Wiederherstellungstest<br/>(Temp entpacken + Prüfwert-Abgleich)"]
    D --> E["Aufbewahrungsfrist<br/>(alte Sicherungen bereinigen)"]
```

---

## Schnellstart

```powershell
# 1. Sicherer Testlauf mit den mitgelieferten Demo-Daten inkl. Restore-Verifikation
.\src\Invoke-BackupVerify.ps1 -SourcePath '.\examples\demo-source' -DestinationPath '.\reports\backups' -VerifyRestore

# 2. Trockenlauf (-WhatIf) vor produktivem Einsatz
.\src\Invoke-BackupVerify.ps1 -SourcePath 'C:\WichtigeDaten' -DestinationPath 'D:\Backups' -RetentionDays 14 -VerifyRestore -WhatIf
```

---

## Autor

**Jan Behrend** – Angehender Fachinformatiker für Systemintegration (FISI)  
Fokus: Windows-Administration, Endpoint-Security, NIS-2-Compliance & PowerShell-Automatisierung.
