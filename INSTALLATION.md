# Installing Quantivo POS on Windows

The app runs on **WampServer** (Apache + PHP + MySQL) at **http://localhost/pos-system**.

> **Folder matters:** the code must live in `C:\wamp64\www\pos-system`. The `.htaccess` file expects exactly that path.

There are two ways to install: the one-click installer (recommended) or the manual steps.

---

## Option 1: One-click install (recommended)

1. Download or clone this repository. If you only have `install.bat`, that works too: it downloads the rest.
2. Double-click **`install.bat`**.
3. Click **Yes** when Windows asks for administrator permission.
4. Wait. The first run downloads several hundred MB. When it finishes, the app opens in your browser.

The installer runs [`installation-helper.ps1`](installation-helper.ps1), which:

| Step | What it does |
|---|---|
| 1 | Installs the Visual C++ runtimes, Git, WampServer, wkhtmltopdf and Node.js with `winget` (skips anything already installed) |
| 2 | Picks WampServer's newest PHP 8.1 – 8.3 and its MySQL |
| 3 | Enables the PHP extensions the app needs: `curl exif fileinfo gd mbstring openssl pdo_mysql zip` |
| 4 | Installs Composer from getcomposer.org (checks the installer's signature) |
| 5 | Starts the WampServer services |
| 6 | Clones the code into `C:\wamp64\www\pos-system` if it isn't there |
| 7 | Runs `composer install`, creates `.env` and the app key, creates the `pos_system` database, runs migrations + seed data, links storage |
| 8 | Checks that PDFs and the login page work, then opens the app |

It is safe to run again. On an existing database it only runs new migrations and does not add demo data.

**Options** (run from PowerShell in the project folder):

```powershell
.\install.bat -SkipNode        # don't install Node.js
.\install.bat -BuildAssets     # also run npm ci + npm run build
```

**Needs:** Windows 10 (1809+) or 11 with **App Installer / winget** ([Microsoft Store](https://apps.microsoft.com/detail/9NBLGGH4NNS1)), and an internet connection.

---

## Option 2: Manual install

### 1. Download and install the software

| Software | Why | Download |
|---|---|---|
| Visual C++ Redistributable 2015–2022 (x64 **and** x86) | WampServer won't start without them | [x64](https://aka.ms/vs/17/release/vc_redist.x64.exe) · [x86](https://aka.ms/vs/17/release/vc_redist.x86.exe) · [all versions](https://learn.microsoft.com/en-us/cpp/windows/latest-supported-vc-redist) |
| **WampServer 3.x** (64-bit) | Apache + PHP 8 + MySQL | [wampserver.com](https://www.wampserver.com/en/) · [mirror + missing VC packages](https://wampserver.aviatechno.net/) |
| **Composer** | Installs the PHP packages | [Composer-Setup.exe](https://getcomposer.org/Composer-Setup.exe) · [download page](https://getcomposer.org/download/) |
| **wkhtmltopdf 0.12.6** | Generates the PDF receipts and invoices | [wkhtmltox-0.12.6-1.msvc2015-win64.exe](https://github.com/wkhtmltopdf/packaging/releases/download/0.12.6-1/wkhtmltox-0.12.6-1.msvc2015-win64.exe) · [all downloads](https://wkhtmltopdf.org/downloads.html) |
| **Git** | Gets the code | [git-scm.com](https://git-scm.com/download/win) |
| Node.js LTS *(optional)* | Only to rebuild CSS/JS. Built files are already committed | [nodejs.org](https://nodejs.org/en/download) |

Install notes:
- **WampServer:** install to the default `C:\wamp64`. In the tray menu choose **PHP → Version → 8.3** (or 8.2). Laravel 10 supports PHP 8.1 – 8.3.
- **Composer:** when it asks for PHP, choose `C:\wamp64\bin\php\php8.3.x\php.exe`.
- **wkhtmltopdf:** keep the default folder `C:\Program Files\wkhtmltopdf`. The app looks for `C:\Program Files\wkhtmltopdf\bin\wkhtmltopdf.exe`. If you install it elsewhere, set `WKHTML_PDF_BINARY` in `.env`.

### 2. Enable PHP extensions

WampServer tray icon → **PHP → PHP extensions**, and tick:
`curl`, `exif`, `fileinfo`, `gd`, `mbstring`, `openssl`, `pdo_mysql`, `zip`.

### 3. Set up the app

Start WampServer and wait for the **green** tray icon. Then, in a terminal:

```bash
cd C:\wamp64\www
git clone https://github.com/TariqGit9/pos-system.git
cd pos-system

composer install
copy .env.example .env
php artisan key:generate
```

Create the database (phpMyAdmin at http://localhost/phpmyadmin, server **MySQL**, user `root`, empty password, or from the command line):

```bash
C:\wamp64\bin\mysql\mysql8.4.7\bin\mysql.exe -uroot -e "CREATE DATABASE pos_system CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci"
```

Create the tables and demo data, and link file storage:

```bash
php artisan migrate --seed
php artisan storage:link
```

Open **http://localhost/pos-system**.

---

## Logging in

Seeding creates the super admin and company accounts listed in
[`database/seeders/SuperUserSeeder.php`](database/seeders/SuperUserSeeder.php). **Change their passwords after the first login.**

- **Super admin:** manages companies (Companies menu). Use **Enter** on a company to work inside it.
- **Company admin:** works inside their own company only.

---

## Troubleshooting

| Problem | Fix |
|---|---|
| WampServer icon stays orange/red | Install both VC++ redistributables; check nothing else uses port 80 (Skype/IIS) or 3306. |
| `Attempt to read property ... on null` on product/sale pages | The company has no currency: open **Settings** and choose a default currency. |
| PDF receipt fails: *"The system cannot find the path specified"* | wkhtmltopdf isn't installed at `C:\Program Files\wkhtmltopdf`. Install it, or set `WKHTML_PDF_BINARY` in `.env`. |
| Database not visible in phpMyAdmin | On the login screen pick **Server: MySQL** (port 3306), not MariaDB. |
| `could not find driver` | Enable `pdo_mysql` (step 2). |
| Images/logos broken | Run `php artisan storage:link`, and check `APP_URL=http://localhost/pos-system` in `.env`. |
| `migrate --seed` fails on an existing database | Seeders only work on an empty database. Use `php artisan migrate` for updates, or `php artisan migrate:fresh --seed` to wipe and start over (**deletes all data**). |
| Deprecation warnings everywhere | You're on PHP 8.4+. Switch to PHP 8.3 in the WampServer menu. |

> WampServer's MySQL defaults to the MyISAM engine. The app forces InnoDB (`config/database.php`), so transactions work. Don't change that setting.
