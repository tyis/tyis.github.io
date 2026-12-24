---
title: "FortiGateカスタムIPSシグネチャ公開（5）：IIS/.NET/Windows Webスタック対応"
date: 2026-12-24 12:00:00 +0900
categories: [セキュリティ, FortiGate, IPS]
tags: [FortiGate, IPS, カスタムシグネチャ, F-SBID, IIS, ASP.NET, Windows, Telerik, HTTP.sys, MSSQL]
description: "FortiGateカスタムIPSシグネチャ公開シリーズ第5回。NemesIIS、HTTP.sys、Cookieless認証悪用、ショートネーム列挙等、IIS/ASP.NET特有の脆弱性、およびTelerik RAU、Web経由MSSQL xp_cmdshell悪用に対応する11件のシグネチャを紹介します。"
excerpt: "IIS/ASP.NETには、Apache/PHP系とは異なる独自の攻撃パターンがあります。Cookieless認証の悪用など、プラットフォーム特有の手口に絞って検知します。"
published: true
comments: true
---

[前回](/セキュリティ/fortigate/ips/fortigate-ips-log4shell-signatures/)はLog4Shell検知シグネチャを紹介しました。第5回は、**IIS/ASP.NET/Windows特有のWebスタック** を狙った攻撃に対応するシグネチャ群です。

- リポジトリ: [tyis/fortigate-custom-ips-signatures](https://github.com/tyis/fortigate-custom-ips-signatures)
- 全文: [signatures/iis-dotnet-windows.conf](https://github.com/tyis/fortigate-custom-ips-signatures/blob/main/signatures/iis-dotnet-windows.conf)

## 収録シグネチャ一覧（11件）

| タグ名 | 対象 | CVE | action |
|---|---|---|---|
| `Web.IIS.NemesIIS.Cookieless.RCE` | IIS Cookieless認証機能の悪用（NemesIIS系） | — | block |
| `Web.IIS.NemesIIS.VBPayload.URI.Monitor` | NemesIIS系VBペイロード | — | pass |
| `Web.IIS.CookielessTraversal.CVE-2026-105519` | IIS Cookieless機構を利用したパストラバーサル | CVE-2026-105519 | block |
| `Web.IIS.ShortName.Enum` | IISショートネーム（8.3形式）列挙 | — | block |
| `Web.IIS.ExtensionObfuscation` | 拡張子難読化（`;`/null文字挿入）によるIIS回避 | — | block |
| `Web.ASPNET.ConfigFile.Exposure` | `web.config`・`global.asax`等、ASP.NET設定ファイルの露出 | — | block |
| `Web.ASPNET.Cookieless.Abuse` | ASP.NET Cookieless機構の悪用 | — | block |
| `Web.DotNet.BinaryFormatter.Body` | .NET BinaryFormatterデシリアライズ攻撃 | — | block |
| `Web.HTTPsys.AcceptEncoding.CVE-2021-31166.Monitor` | HTTP.sys（Windowsカーネルドライバ） | CVE-2021-31166 | pass |
| `Web.Telerik.RAU` | Telerik UI RadAsyncUpload | — | block |
| `Web.MSSQL.XpCmdshell.URI` | Web経由のMSSQL `xp_cmdshell`等の呼び出し試行 | — | block |

## 代表的なシグネチャの読み方

### Cookieless認証の悪用（NemesIIS系）

```
--pcre "/[(]X[(].*(HttpContext|Diagnostics[.]Process)/i"
```

IISのCookieless（Cookie不使用）セッション機構は、URLのパスにセッション識別子を埋め込む古い仕組みですが、この構造を悪用して任意のコードを実行させる攻撃手法が確認されています。`(X(...)` という特徴的な構造の中に`HttpContext`や`Diagnostics.Process`といった.NETのリフレクション/プロセス実行につながるキーワードが含まれるかを検知します。

関連する3件（`NemesIIS.Cookieless.RCE`、`NemesIIS.VBPayload.URI.Monitor`、`CookielessTraversal.CVE-2026-105519`）は、同じCookieless機構の異なる悪用パターンに対応したものです。1つの脆弱性クラスでも、観測された手口のバリエーションごとに個別のシグネチャとして追加しています。

### HTTP.sys（CVE-2021-31166）

```
--pcre "/[\x0d\x0a]accept-encoding:[^\x0d\x0a]*,[ ]+,/i"
```

Windowsのカーネルドライバ`HTTP.sys`における解放後使用（use-after-free）の脆弱性です。`Accept-Encoding`ヘッダーに特定の空要素パターン（連続するカンマ）が現れることが既知のトリガー条件の一つであるため検知対象としていますが、**カーネルレベルのメモリ破壊系脆弱性のため確度は高くなく、モニターモード（`pass`）に留めています。**

## 導入時の注意

本バンドルは`block`と`pass`が混在しています。`.Monitor`サフィックスが付いているシグネチャ（`NemesIIS.VBPayload.URI`、`HTTPsys.AcceptEncoding`）は、検知条件が間接的・推測的なものであるため、まず観測目的で運用することを推奨する設計です。

## 弊社での運用について

Windows/IIS環境はApache/PHP系とは異なる独自の攻撃パターンを持ちます。弊社ではWindows Server環境の運用実績をもとに、IIS/ASP.NET特有の手口にも対応したシグネチャを継続的に追加しています。

## お問い合わせ

📍 **東洋インターネットサービス株式会社**: [https://www.tyis.co.jp/](https://www.tyis.co.jp/){:target="_blank"}

📧 **メール**: [info@tyis.co.jp](mailto:info@tyis.co.jp)

---

*次回は、Exchange・SharePoint・Confluenceなど、企業基幹グループウェア製品を狙った著名RCE脆弱性への対応シグネチャを紹介します。*
