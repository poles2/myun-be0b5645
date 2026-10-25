/
[minimum sdk 35]

⛔️0 viruses of all files 
----
⚠️Antivirus scanners can detect viruses because it has an antivirus component. It cleans viruses and more. 

# Myun - Ultimate Protection Shield v8.3 (Mobile & PC)

Myun v8.3 is the most advanced protection system designed for both mobile devices (Termux/Android) and Windows PCs. It features proactive neutralization, attack reflection, and deep system recovery.
# MYUN v8.5 ULTIMATE FORTRESS SHIELD

**Najpotężniejszy silnik ochronny, jaki kiedykolwiek stworzono. Niepokonany. Niepowstrzymany. Synergia wieloplatformowa.**

---

## 🛡️ Obrona rdzenia (ponad 350 warstw)
- **Ultimate Un-Shield Engine**: Cofa zmiany w systemie, czyści ciągi wirusów i przywraca integralność sprzętu (mikrofon/kamera/głośniki).
- **HACK-REFLECT V2**: Automatycznie wykrywa adresy IP intruzów (v4/v6) i przekazuje 100% obciążenia procesora/sieci atakującemu.
- **Celowanie MIL-SPEC**: Śledzenie IP-GPS z mapowaniem kierunkowym (N, S, W, W) i identyfikacją systemu operacyjnego intruza.
- **Critical Process Shield**: (PC) Oznaczono jako krytyczny dla systemu. Zakończenie powoduje natychmiastowy BSOD, aby zapobiec wyciekowi danych.
- **Early-Boot Guardian**: Uruchamia się za pomocą `Userinit`, aby chronić system przed załadowaniem pulpitu.

---

## ⌨️ Polecenia terminala (wersja PC - PowerShell/EXE)
Wprowadź je w pomarańczowym polu terminala na dole:

### ⚙️ SYSTEM I CORE
- `help`: Wyświetla pełną listę poleceń wojskowych.
- `un all`: Uruchom pełne odzyskiwanie master i wymuszanie ochrony.
- `scan router`: Dokładne skanowanie lokalnej bramy i tabeli ARP.
- `scan services`: Audyt usług systemu Windows w poszukiwaniu ukrytych backdoorów.
- `scan errors`: Sprawdź dzienniki zdarzeń systemu Windows w poszukiwaniu krytycznych błędów systemowych.
- `repair system`: Napraw rejestr (BAD_SYSTEM_CONFIG_INFO) i BCD.
- `diag network`: Wyczyść DNS, zresetuj Winsock i zoptymalizuj stos IP. - `lock remote`: Natychmiastowe zablokowanie całego zdalnego dostępu (RDP, AnyDesk, VNC).
- `kernel scan`: Weryfikacja pliku `ntoskrnl.exe` i sygnatur sterowników.
- `ps`: Wyświetla listę aktywnych procesów wraz ze statusem bezpieczeństwa.

### 🔍 SKANOWANIE ZAAWANSOWANE
- `scan full`: Skanuje cały komputer, w tym System32 i Root.
- `scan integrity`: Wykrywa ukryte pliki wirusów bez formatu/rozszerzenia.
- `scan vision`: Analiza pakietów cyfrowego monitoringu CCTV w celu wykrycia sygnatur intruzów.
- `scan hide`: Wykrywa ukryte złośliwe oprogramowanie i ukryte procesy kradzieży.
- `scan dangerous`: Blokuje wektory ataków zero-day i zero-click.
- `scan image`: Wykrywa złośliwy kod ukryty w plikach graficznych.

### 🚑 ODZYSKIWANIE (UN-SERIES)
- `unblocked`, `un dialer`, `un risk`, `un hacked`, `un trojan`, `un paidned`.
- `un virus`, `un rat`, `un ransomware`, `un spyware`, `un rootkit`, `un worm`.
- `un credentials` : Chroni LSASS przed przechwytywaniem pamięci.
- `un token` / `un session` : Neutralizuje kradzież sesji/tokenów.
- `un (android|mac|windows) data` : Odzyskuje dane z określonych platform.
- `un (application|program|file|system) overwrite` : Cofa złośliwe nadpisanie.

### ⚔️ WALKA I UKRYCIE
- `disconnect hack` : Wymuś przerwanie aktywnych sesji hakera.
- `geo destruct`: Zlokalizuj intruza i zniszcz dane terminala w źródle.
- `block [ip]`: Ręczna blokada określonego adresu IPv4/IPv6.
- `block spam`: Filtruj przychodzące wektory spamu/phishingu.
- `clear root`: Oczyść katalog główny i sektory rozruchowe.

---

## 🐧 Polecenia terminala (wersja Linux/WSL - myun.sh)
Wpisz interaktywnie poniższe polecenia, gdy tarcza jest aktywna:
- `bash myun.sh --menu`: kolorowe menu terminalowe z dostępem do istniejących lokalnych audytów. Menu nie zmienia domyślnego trybu `--scan`; blokada awaryjna wymaga wpisania `ISOLATE` i potwierdzenia polecenia.
- `help`: Wyświetl polecenia obrony Linuksa.
- `un all`: Wymuś wszystkie ponad 350 warstw w systemie Linux/WSL.
- `scan`: Wykonaj diagnostykę sieci i bramy.
- `fix`: Napraw stos sieciowy i opróżnij pamięć podręczną tras.
- `logs`: Wyświetl logi bezpieczeństwa w czasie rzeczywistym.
- `exit`: Bezpiecznie wyłącz tarczę.

### Audyt dysku i lista wykluczeń

`myun.sh --vuln-scan /` wykonuje read-only audyt aktualizacji pakietów oraz plików z prawem zapisu dla każdego użytkownika i bitami SUID/SGID. Skan nie usuwa ani nie blokuje plików.
`myun.sh --security-check` wykonuje dodatkowy audyt tylko do odczytu: uprawnienia ważnych plików `/etc`, konta z UID 0, efektywne ustawienia SSH, dostępność reguł firewalla i aktualizacje pakietów APT. Wiersze `[REVIEW]` wymagają ręcznej weryfikacji; skrypt nie zmienia ustawień. Pliki tworzone przez skrypt otrzymują prywatne uprawnienia domyślne (`umask 077`).

- `myun.sh --exclusions`: pokaż listę wykluczeń.
- `myun.sh --add-exclusion /ścieżka`: dodaj absolutną ścieżkę do wykluczeń.
- `myun.sh --remove-exclusion /ścieżka`: usuń ścieżkę z listy.

Lista jest przechowywana domyślnie w `~/.config/myun/exclusions.txt`. Można zmienić lokalizację przez zmienną `MYUN_EXCLUSIONS_FILE`. Każda linia to osobna ścieżka, a linie zaczynające się od `#` są komentarzami.

### Lista IP

- `myun.sh --ip-scan`: pokaż IP wykryte w aktywnych połączeniach oraz podziel je na bezpieczne, odrzucone i nieklasyfikowane.
- `myun.sh --status`: pokaż czas ostatniego skanu i liczniki adresów.
- `myun.sh --logs`: pokaż ostatnie wpisy skanu, w tym kategorie adresów IP.
- `myun.sh --add-rejected-ip 203.0.113.10`: dodaj adres do lokalnej denylisty.
- `myun.sh --remove-rejected-ip 203.0.113.10`: usuń adres z denylisty.
- `myun.sh --rejected-ips`: pokaż denylistę.
- `sudo myun.sh --block-rejected`: zastosuj lokalne reguły DROP wyłącznie dla adresów z denylisty.
- `sudo myun.sh --auto-defend`: wykonaj jednorazowy raport połączeń i lokalnie zablokuj tylko adresy z denylisty.
- `sudo env MYUN_CONFIRM_LOCKDOWN=YES bash myun.sh --lockdown`: odrzuć nowe połączenia przychodzące lokalnie, zachowując loopback i już ustanowione połączenia.
- `sudo bash myun.sh --unlock`: usuń tylko reguły lockdownu utworzone przez MYUN.
- `sudo env MYUN_CONFIRM_EMERGENCY_LOCKDOWN=YES bash myun.sh --emergency-lockdown`: awaryjnie odrzuć nowe połączenia przychodzące na tym komputerze; loopback i ustanowione połączenia pozostają dozwolone, ruch wychodzący nie jest zmieniany.
- `sudo bash myun.sh --remove-emergency-lockdown`: usuń wyłącznie rozpoznane reguły awaryjnej izolacji MYUN. W razie pracy zdalnej pamiętaj, że nowe połączenie administracyjne może nie być możliwe przed usunięciem izolacji.

Bezpieczne oznaczają wyłącznie adresy loopback, prywatne i link-local. Publiczne adresy trafiają do `UNCLASSIFIED`, chyba że zostały ręcznie dodane do denylisty. Raport nie blokuje połączeń i nie identyfikuje automatycznie właściciela adresu.
Na Androidzie/Termuxie bez roota system ogranicza dostęp do ARP i aktywnego wykrywania urządzeń. `--ip-scan` zgłasza wtedy brak dostępności i nie wysyła sond sieciowych; nie jest to pełny skan podsieci. Poza Androidem pokazuje tylko aktywne połączenia ustanowione, dzieli je na lokalne i globalne oraz opcjonalnie wyświetla GeoIP publicznego adresu przez lokalne `geoiplookup` lub bazę wskazaną w `MYUN_GEOIP_DB`. Publiczny adres jest oznaczony jako zdalny do weryfikacji, nie jako automatycznie potwierdzony haker.
`myun.sh --activity-audit` wykonuje dodatkowy audyt CPU, load average i liczby aktywnych połączeń. Wynik `MEDIUM/HIGH REVIEW` jest tylko wskaźnikiem do ręcznej kontroli; samo obciążenie nie potwierdza włamania.
`--auto-defend` blokuje teraz wyłącznie adres z denylisty, dla którego lokalne logi SSH/journald zawierają nieudane uwierzytelnienie (`Failed password`, `Invalid user` lub `authentication failure`). Bez takiego dowodu raportuje sytuację i nie zmienia firewalla.
`myun.sh --intrusion-check` analizuje lokalne zdarzenia uwierzytelniania SSH: nieudane/odrzucone próby i udane logowania, grupując liczbę zdarzeń według adresu źródłowego. Dziennik systemowy (`journalctl`) domyślnie obejmuje ostatnie 24 godziny; okno można zmienić przez `MYUN_INTRUSION_WINDOW="7 days ago"`. Z plików `/var/log/auth.log` i `/var/log/secure` czyta najwyżej ostatnie 5000 wierszy na plik — te wpisy nie są filtrowane według czasu. Audyt jest tylko do odczytu; brak wpisów nie dowodzi, że włamania nie było.
`myun.sh --startup-audit` inwentaryzuje lokalne zadania cron, katalogi usług systemd, usługi włączone przez systemd i autostart bieżącego użytkownika. Wskazuje systemowe pliki startowe, które nie należą do roota lub są zapisywalne przez grupę/innych. To raport do ręcznej weryfikacji, nie werdykt o złośliwym oprogramowaniu; skrypt nie zatrzymuje usług ani nie zmienia plików.
`myun.sh --integrity-audit` wykonuje lokalny, tylko do odczytu przegląd trybu UEFI i Secure Boot (jeśli `mokutil` jest dostępny), widoczności TPM, montowania `/boot` oraz różnic plików raportowanych przez bazę pakietów `dpkg` lub `rpm`. Różnice mogą wynikać z legalnych aktualizacji/konfiguracji. To nie jest kryptograficzna weryfikacja całego łańcucha rozruchowego ani firmware — brak raportowanych różnic nie dowodzi, że urządzenie jest czyste.
`myun.sh --system-audit` łączy istniejące lokalne audyty z dodatkowymi odczytowymi kontrolami: kernel i jego flagę taint, ostatnie ostrzeżenia dziennika jądra (jeśli dostępne), właścicieli/uprawnienia katalogów krytycznych, montowania `/`, `/boot`, `/home` i `/tmp`, miejsce i inode'y, widoczne urządzenia blokowe oraz wskaźniki szyfrowania. Gdy `smartctl` jest dostępny, pyta wyłącznie o status SMART (nie uruchamia testu dysku). Następnie uruchamia audyty plików root, pakietów, autostartu i konfiguracji. To inwentaryzacja lokalna — nie wykrywa niezawodnie rootkitów ani nie potwierdza integralności firmware'u. W WSL/kontenerach część informacji sprzętowych może być niedostępna.
`myun.sh --repair-guide` pokazuje widoczne dyski, mapowanie montowań i dostępne narzędzia, a następnie prowadzi przez bezpieczną kolejność odzyskiwania danych, systemu plików, bootloadera i firmware. `sudo myun.sh --disk-scan /dev/sdb1` uruchamia wyłącznie skan bez naprawy na wskazanej, odmontowanej partycji: `e2fsck -fn` (ext), `xfs_repair -n` (XFS), `btrfs check --readonly` lub `fsck.fat -n` (FAT). Skrypt odmawia skanowania zamontowanego woluminu, całego dysku oraz nieobsługiwanych typów; skan może nadal obciążyć dysk i nie zastępuje kopii danych.

`sudo myun.sh --disk-repair /dev/sdb1` sprawdza, a w razie wykrycia błędów pozwala naprawić linuksowy system plików na odmontowanej partycji ext2/3/4 lub FAT; nie jest to polecenie do woluminów Windows. Najpierw uruchamia skan bez zapisu (`e2fsck -fn` lub `fsck.fat -n`). Naprawa następuje tylko gdy skan zgłosi błędy i po oddzielnym potwierdzeniu konkretnego urządzenia oraz potwierdzeniu `BACKUP VERIFIED`; narzędzie naprawcze działa interaktywnie, bez automatycznego „yes to all”. Wymagane są root i terminal. Naprawa zapisuje metadane i może spowodować utratę uszkodzonych plików; przedtem wykonaj i zweryfikuj kopię. Całe dyski, aktywny swap, zamontowane partycje i nieobsługiwane systemy plików są odrzucane. Automatyczna naprawa XFS/Btrfs i zapis MBR/GPT/EFI/firmware nie są dostępne.

W natywnym GUI Windows wpisz `disk repair C:` (zastąp `C:` literą woluminu NTFS). MYUN uruchomi `chkdsk /scan`, pokaże wynik, a dopiero po osobnym potwierdzeniu naprawy i potwierdzeniu kopii uruchomi `chkdsk /f` w widocznym oknie. `/f` poprawia błędy systemu plików; jeśli wolumin jest używany, Windows może zaproponować odmontowanie albo zaplanowanie naprawy na następny restart. Polecenie wymaga uruchomienia GUI jako administratora. Nie jest to usuwanie dowolnych plików ani naprawa bad sektorów; do woluminów innych niż NTFS ta akcja nie jest dostępna. W WSL uruchamiaj narzędzia Windows natywnie w Windows — nie naprawiaj woluminu Windows przez `fsck`. Przewodnik sam nie uruchamia napraw.
`myun.sh --firewall-audit` pokazuje lokalne gniazda nasłuchujące oraz dostępne reguły UFW, nftables i iptables. To kontrola konfiguracji własnego hosta: nie wysyła sond do innych maszyn, nie zmienia zapory i nie potwierdza zewnętrznej osiągalności usług ani odporności na obejście. Rzeczywisty test ekspozycji z sieci wykonuj wyłącznie z upoważnionego systemu testowego i w zatwierdzonym zakresie.
`myun.sh --listening-audit` raportuje nasłuchujące porty i PID-y procesów, jeśli system pozwala je odczytać. `MYUN_CONFIRM_BLOCK_PORT=YES sudo myun.sh --block-port 8080` blokuje przychodzący TCP/UDP na wskazanym porcie; proces nie jest zabijany.
`myun.sh --blocklist` pokazuje widoczną listę reguł blokujących zastosowanych przez skrypt. Domyślna lokalizacja to `~/.config/myun/blocklist.txt`, którą można zmienić przez `MYUN_BLOCKLIST_FILE`.
Zakresy `10.0.0.0/8`, `172.16.0.0/12` i `192.168.0.0/16` są prywatne, nie globalne. Ich blokowanie wykonuje `MYUN_CONFIRM_BLOCK_PRIVATE=YES sudo myun.sh --block-private` i może odciąć LAN, WSL, Termux lub router.
Żądany zakres `1.x.x.x-255.x.x.x` blokuje `MYUN_CONFIRM_BLOCK_IPV4=YES sudo myun.sh --block-ipv4`. To blokada całego przychodzącego IPv4 poza `0.0.0.0`, również adresów prywatnych, więc może całkowicie odciąć łączność.
Do obsługi telefonu przez ADB z komputera użyj `myun.sh --adb-devices`, aby sprawdzić połączenie, a następnie `myun.sh --adb-grant com.example.app android.permission.CAMERA android.permission.ACCESS_FINE_LOCATION`. Cofanie wykonuje `myun.sh --adb-revoke com.example.app android.permission.CAMERA`. Nie wymaga to roota, ale wymaga włączonego debugowania USB lub bezprzewodowego oraz zaakceptowania klucza ADB na telefonie. Przy wielu urządzeniach ustaw `MYUN_ADB_SERIAL`.
`myun.sh --adb-status com.example.app android.permission.CAMERA` pokazuje status uprawnienia, a `myun.sh --security-check` wykonuje lokalny audyt tylko do odczytu. Sprawdza też uprawnienia katalogów i plików `authorized_keys`, ustawienie SSH `PermitEmptyPasswords` oraz wybrane ustawienia bezpieczeństwa jądra. Wartości zalecane zależą od dystrybucji i zastosowania systemu — wyniki `[REVIEW]` są wskazówką do weryfikacji, a nie automatyczną naprawą. Skrypt odrzuca nieautoryzowane urządzenia ADB, nieistniejące pakiety i specjalne uprawnienia wymagające osobnej obsługi Androida.
Blokowanie jest osobną, jawną operacją i nie wysyła ruchu zwrotnego do żadnego adresu.
Automatyczna obrona nie wykonuje refleksji, skanowania cudzych systemów, ataków zwrotnych ani uruchamiania narzędzi ofensywnych; chroni wyłącznie ten komputer.
Lockdown dotyczy tylko lokalnego firewalla; w WSL nie odłącza urządzeń od routera ani całego Windowsa.

---

## 📱 Parzystość terminala (wersja APK)
Wersja na PC jest teraz w 100% kompatybilna z zestawem poleceń APK:
# 🛡️ MYUN ULTIMATE PROTECTION - Dokumentacja Poleceń

Oto kompletna lista poleceń dostępnych w terminalu MYUN, zaprojektowana do wykrywania, neutralizowania i naprawiania zaawansowanych ataków hakerskich oraz nadpisanych systemów.

## 🔎 Skanowanie i Wykrywanie (Scanning)
| Komenda | Opis |
| :--- | :--- |
| `scan router` | Głęboki skan podsieci /24, wykrywanie ukrytych tuneli RAT i analiza ARP bramy. |
| `scann all process` | Skanowanie wszystkich procesów systemowych i zamykanie niebezpiecznych zadań w zakresie THEFT-DANGEROUS. |
| `scan dangerous` | Skanowanie pod kątem ataków Zero-Click, Zero-Day i aktywnych trojanów RAT. |
| `hardware scann` | Skanowanie rejestrów CPU/GPU oraz weryfikacja integralności firmware'u sprzętowego. |
| `skan routera` | Alternatywna komenda dla polskiej wersji językowej. |

## 🛠️ Naprawa Nadpisanego Systemu (Overwrite & System Fix)
| Komenda | Opis |
| :--- | :--- |
| `fix-settings` | Resetuje uprawnienia "Modify System Settings", usuwa hakerskie nakładki (overlays) i przywraca kontrolę nad ustawieniami. |
| `un-overwrite-apps` | Analizuje sumy kontrolne aplikacji systemowych i usuwa złośliwe nadpisania w `/system/priv-app`. |
| `restore-sys-apps` | Wymusza reinstalację i przywrócenie fabrycznego kodu binarnego usług systemowych. |
| `deep-fix` | Siłowa naprawa uszkodzonych i nadpisanych sektorów partycji `/system`, `/vendor` i `/product`. |
| `sys-rebuild` | Pełna odbudowa struktury partycji w trybie RAW, usuwająca "zabezpieczone" zmiany hakerskie. |
| `fix bootloader` | Analiza i naprawa sektorów rozruchowych MBR/GPT oraz usuwanie złośliwego kodu z boot-sektorów. |
| `fix firmware` | Porównywanie firmware'u z sumami producenta i wstrzykiwanie bezpiecznych łatek (Hardened Firmware). |

## ⚔️ Aktywna Obrona i Neutralizacja (Un-Commands)
| Komenda | Opis |
| :--- | :--- |
| `activate all` | Aktywacja wszystkich 326+ warstw ochrony jednocześnie (Shield Matrix ARMED). |
| `shield-max` | Maksymalny tryb czułości tarczy: blokowanie wszystkich wejść, portów i izolacja jądra. |
| `un-block` | Całkowite czyszczenie i resetowanie reguł firewall (iptables) do stanu fabrycznego. |
| `un-all` | Całkowite czyszczenie piaskownicy aplikacji, usunięcie telemetrycznych danych sesji i reset lokalny. |
| `un-hacked` | Usuwanie złośliwych ciągów znaków (virus strings) z partycji `/system`, `/boot` i `/root`. |
| `un-spyware` | Odcinanie dostępu do mikrofonu/kamery dla nieautoryzowanych procesów. |
| `un-ransom` | Heurystyczna neutralizacja procesów szyfrujących i próba przywrócenia integralności plików. |
| `un-pegasus` | Specjalistyczne czyszczenie z zaawansowanych backdoorów inwigilacyjnych i szpiegowskich. |
| `un-dialers` | Wykrywanie i zabijanie skryptów wykonujących nieautoryzowane połączenia. |
| `un-trojans` | Zamykanie połączeń Command & Control (C&C) i neutralizacja trojanów. |
| `un-superscripted` | Dekodowanie i usuwanie złośliwych ładunków ukrytych w nadpisanych skryptach systemowych. |
| `un risk malware safeguard` | Uruchomienie procedury bezpieczeństwa zabijającej procesy zidentyfikowane jako malware. |

## 🛰️ Namierzanie i Kontrofensywa (Hacker Trace & Strike-Back)
| Komenda | Opis |
| :--- | :--- |
| `show active hackers` | Wyświetla listę aktualnie namierzonych intruzów wraz z ich statusem (np. RAT TERMINATED). |
| `show hacker ip` | Lokalizuje ostatnie aktywne IP hakera i wyświetla jego region na mapie zagrożeń. |
| `hacker-gps` | Pobiera precyzyjne koordynaty GPS napastnika wraz z linkami do Google Maps. |
| `hacker-map` | Generuje linki do wizualizacji lokalizacji napastnika (Moskwa, Pjongjang itp.). |
| `trace-cam` | Aktywne namierzanie kamery urządzenia napastnika i wysłanie sygnału paraliżującego interfejs wideo. |
| `trace-mic` | Namierzanie mikrofonu napastnika i wysłanie fali szumu (white-noise feedback loop). |
| `hacker-hardware` | Identyfikacja sprzętu (ID procesora, model urządzenia) używanego przez włamywacza. |
| `localizated ip` | Finalna procedura geokalizacji i wysłanie sekwencji niszczącej do terminala napastnika. |

## 🌐 Kontrola Sieci (Network Control)
| Komenda | Opis |
| :--- | :--- |
| `block rat connection` | Natychmiastowe odcięcie połączenia RAT na bramie (użycie: `block rat connection giweway =192.168.0.1`). |
| `block spam all` | Aktywacja filtrów blokujących 100% spamu i komunikacji szpiegowskiej. |
| `block connection out` | Blokada nieautoryzowanego wychodzącego transferu danych (Egress firewall). |
| `un connect all` | Natychmiastowa izolacja sieciowa – rozłączenie wszystkich aktywnych połączeń. |
| `un-trace` | Wykonanie szczegółowego śledzenia trasy pakietów w sieci globalnej. |

## 🧠 Moduły Specjalistyczne (System Hardening)
| Komenda | Opis |
| :--- | :--- |
| `un-ssl` | Weryfikacja certyfikatów i wzmocnienie tuneli SSL-Pinning. |
| `un-dns` | Oczyszczanie zapytań DNS pod kątem spyware, phishing i rogue-redirects. |
| `un-waf` | Aktywacja Web Application Firewall (ochrona przed SQLi, XSS, CSRF). |
| `un-brute` | Blokada i automatyczne banowanie IP próbujących ataków siłowych na hasła. |
| `un-sandbox` | Reinforcing izolacji procesów w kontenerach o wysokiej entropii. |
| `un-pegasus` | Procedura neutralizacji exploitów typu Zero-Click. |

## 🧪 Narzędzia Odzyskiwania (Data Integrity)
| Komenda | Opis |
| :--- | :--- |
| `decoding` | Analiza plików via silnik neuronowy i przywracanie sum kontrolnych plików zainfekowanych. |
| `de changes` | Cofanie zmian w interfejsie użytkownika i modyfikacjach systemowych. |
| `de compresion` | Rozpakowywanie chronionych warstw danych i weryfikacja ich integralności. |
| `clear all virus` | Całkowita sanityzacja partycji root ze złośliwych ciągów znaków. |

---
**Uwaga:** System MYUN działa w trybie **Absolute Protection**. Każda komenda wpisana w terminalu jest natychmiastowo synchronizowana z silnikiem jądra systemu i macierzą ochrony. Wpisz `help` w aplikacji, aby zobaczyć skróconą wersję tej listy.


---

## ⚠️ Ostrzeżenie dotyczące bezpieczeństwa
MYUN v8.5 to narzędzie bezpieczeństwa wysokiego poziomu. Wymusza **RtlSetProcessIsCritical**. W trybie administratora nie należy wymuszać zakończenia procesu za pomocą narzędzi zewnętrznych; należy użyć **Secure Exit** z zasobnika systemowego, aby zapobiec błędom TCB/jądra.

**NIEOSTATECZNE: OCHRONA WYMUSZONA. WSZYSTKO NAPRAWIONE.** 🛡️💎🚀
### Instalacja i Pliki:
- **myun.sh**: Skrypt dla Linux/Termux (Android).
- **myun.bat**: Główny starter dla Windows.
- **myun_gui.ps1**: Natywny interfejs graficzny Windows (PowerShell).
- **myun.main.kts**: Wersja Kotlin (wymaga Android Studio/JDK).
- **myun_silent.vbs**: Cichy start bez okna konsoli.
### Nowości w wersji v8.3:
- **Kompaktowe GUI**: Przebudowany interfejs graficzny, który mieści ponad 20 systemów ochrony w małym, czytelnym oknie.
- **System Powiadomień**: Ochrona "myun" informuje o zablokowanych próbach ataku bezpośrednio przez powiadomienia Windows.
- **Un Re-Attack & Master Recovery**: Rozszerzone systemy odpierania ponownych ataków i przywracania integralności kodu.
- **Data Grabber & Keylogger Shield**: Aktywna blokada skryptów kradnących dane i logujących klawisze.
- **Optymalizacja**: Program zużywa minimalne zasoby systemowe, działając płynnie w tle.

### Główne Funkcje:
- **Strażnik-Reflektor:** Automatycznie przekierowuje wykryte ataki z powrotem do adresu IP źródła.
- **Consent Guard:** Blokuje nieautoryzowane przesyły danych bez zgody użytkownika.
- **Universal Un-All:** Tryb master recovery naprawiający wszystkie luki bezpieczeństwa (Status: FIXED ALL).
- **Deep String Scanning:** Skanowanie integralności kodu i usuwanie zmian wprowadzonych przez wirusy.
- **Global Threat Shield:** Blokowanie ataków DDoS, Phishing oraz Brute Force.

## Instalacja i Uruchomienie

### Windows (Zalecane)
1. Uruchom **`myun.bat`** aby włączyć dashboard i GUI.
2. Aby program startował z systemem, skopiuj skrót do **`myun_silent.vbs`** do folderu Autostart (`shell:startup`).
3. **Ważne:** Dla najlepszej wydajności i zaawansowanego monitorowania sieci (komenda `ss`), zainstaluj **WSL**
 (Windows Subsystem for Linux).
#
`Jeśli masz wsl możesz sprawdzić podsieć  bez tego ip hakerów nie są widoczne`

### Android (Termux)
1. Uruchom `bash myun.sh`.
---

cyberguard
---
|name. |type|layers|more info|
| :--- | :--- |:---| :---|
|program|tool|500| how use|used for self-defense
|cyberguard|secturity/guard|add new 150 tools|used for self-defense|
|cybersec|decipher|unblocked|undo|more..|
---
## Darowizny (Donations)
Jeśli Myun Ci pomaga, możesz wesprzeć projekt:
- **Revolut:** `@piotr120`
- **Bitcoin:** `1BDRcUWDLCvxHhxm9yScH7GTPY8D4wvJ5t`

---
*Autor: Piotr (@piotr120)*
"Jak tarcza, odbijająca ataki prosto w hakera."
