---
title: "FortiGateカスタムIPSシグネチャ公開（3）：偵察・スキャニング検知"
date: 2026-12-24 11:00:00 +0900
categories: [セキュリティ, FortiGate, IPS]
tags: [FortiGate, IPS, カスタムシグネチャ, F-SBID, スキャナー, 偵察, パストラバーサル, SQLi, 情報漏えい]
description: "FortiGateカスタムIPSシグネチャ公開シリーズ第3回。既知スキャナーのUser-Agent、パストラバーサル、機密ファイル探索、デバッグエンドポイント露出など、攻撃準備段階の偵察行動を検知する11件のシグネチャを紹介します。"
excerpt: "本格的な攻撃の前には、ほぼ必ず偵察（スキャニング）が行われます。攻撃そのものを遮断する前段階として、偵察行動自体を検知・遮断することでIPアドレス単位の早期ブロックにつなげます。"
published: true
comments: true
---

[前回](/セキュリティ/fortigate/ips/fortigate-ips-php-cms-rce-signatures/)はPHP/CMS脆弱性対応シグネチャを紹介しました。第3回は、本格的な攻撃に先立つ **偵察・スキャニング行動** を検知するシグネチャ群です。

- リポジトリ: [tyis/fortigate-custom-ips-signatures](https://github.com/tyis/fortigate-custom-ips-signatures)
- 全文: [signatures/recon-scanning.conf](https://github.com/tyis/fortigate-custom-ips-signatures/blob/main/signatures/recon-scanning.conf)

## 収録シグネチャ一覧（11件）

| タグ名 | 検知対象 | action |
|---|---|---|
| `Web.Scanner.UserAgent` | zgrab・masscan・sqlmap・nikto・nuclei・acunetix等、既知スキャナーのUser-Agent | block |
| `Web.PathTraversal.etc_passwd.URI` | `/etc/passwd`への直接的なパストラバーサル | block |
| `Web.PathTraversal.Generic` | `../`の連続等、汎用パストラバーサルパターン | block |
| `Web.SensitiveFile.Probe` | `.env`・`.git`・`.aws`・`.ssh`・`id_rsa`等、機密ファイルの探索 | block |
| `Web.DebugEndpoint.Exposed` | Spring Boot Actuator・Jolokia・heapdump等、デバッグエンドポイントの露出確認 | block |
| `Web.SQLi.URI` | `UNION SELECT`・`information_schema`等、汎用SQLインジェクション | block |
| `Web.PHPInfo.Probe.Monitor` | `phpinfo.php`等の情報漏えいファイル探索 | pass |
| `Web.phpMyAdmin.Setup.Probe` | phpMyAdminのセットアップ画面探索 | block |
| `Web.PHP.FrameworkFile.Probe` | Composer・Laravelログ・PHPUnit設定等、フレームワーク内部ファイルの探索 | block |
| `Web.LFI.proc_self_environ.URI` | `/proc/self/environ`を利用したLFI | block |
| `Web.IoT.CmdInjection.Downloader.URI` | `wget`/`curl`/`tftp`によるダウンローダー型コマンドインジェクション | block |

## 代表的なシグネチャの読み方

### 既知スキャナーのUser-Agent検知

```
--pcre "/User-Agent:[ \t]*(?:[^\r\n]*(?:zgrab|masscan|sqlmap|nikto|nuclei|acunetix|nessus|dirbuster|gobuster|wpscan)|hello, ?world[ \t]*\r)/i"
```

インターネット全体をスキャンするツール（zgrab、masscan等）や、脆弱性診断ツール（sqlmap、nikto、nuclei等）のデフォルトUser-Agentを検知します。正規の脆弱性診断（自社発注分）を行う際は、このシグネチャに事前に引っかかることを想定して除外設定をしておく必要があります。

### 機密ファイル探索

```
--pcre "/(?:[/][.](?:env|git|svn|hg|aws|ssh|bash_history|ds_store|htpasswd|htaccess)(?![A-Za-z0-9_-])|[/]id_rsa(?![A-Za-z0-9_-])|wp-config[.]php(?:~|[.](?:bak|old|orig|save|swp|txt|zip))|[.]php~|[/]wp-content[/]debug[.]log)/i"
```

`.env`ファイルの直接取得や、エディタが残すバックアップファイル（`wp-config.php.bak`等）への探索を一括で検知します。デプロイ時に一時ファイルを消し忘れることは実務上よくあるため、この種の探索自体を検知しておくことは実害発生前の早期発見に役立ちます。

## 導入時の注意

`Web.PHPInfo.Probe.Monitor`のみ、意図的に`action pass`（モニター）で運用しています。phpinfo探索は偵察行動として記録しておく価値はあるものの、単体で遮断するほどの確度ではないという判断です。他のシグネチャも、正規の監視ツール・診断ツールのUser-Agentと衝突しないか、導入前にご確認ください。

## 弊社での運用について

偵察行動の早期検知は、本格的な攻撃に移行する前にIPアドレス単位でブロックするための重要な一手です。弊社ではFortiGateのIPS検知結果をSuricata/Wazuhと連携させ、検知のみで終わらせず自動的な送信元ブロックまで一体で運用しています。

## お問い合わせ

📍 **東洋インターネットサービス株式会社**: [https://www.tyis.co.jp/](https://www.tyis.co.jp/){:target="_blank"}

📧 **メール**: [info@tyis.co.jp](mailto:info@tyis.co.jp)

---

*次回は、2021年に世界中を揺るがしたLog4Shell（CVE-2021-44228）の検知シグネチャを紹介します。*
