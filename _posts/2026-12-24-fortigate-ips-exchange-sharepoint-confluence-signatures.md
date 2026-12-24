---
title: "FortiGateカスタムIPSシグネチャ公開（6）：Exchange/SharePoint/Confluenceエンタープライズ製品対応"
date: 2026-12-24 12:30:00 +0900
categories: [セキュリティ, FortiGate, IPS]
tags: [FortiGate, IPS, カスタムシグネチャ, F-SBID, Exchange, ProxyShell, ProxyLogon, SharePoint, ToolShell, Confluence]
description: "FortiGateカスタムIPSシグネチャ公開シリーズ第6回。ProxyShell/ProxyLogon（Exchange）、ToolShell（SharePoint）、Confluenceの認証不要ファイル読み取りなど、企業基幹グループウェア製品を狙った著名RCE脆弱性に対応する4件のシグネチャを紹介します。"
excerpt: "社内の基幹グループウェアは、一度侵害されると被害範囲が全社に及ぶ高価値標的です。公表直後から広く悪用される傾向が強いため、優先度高く対応しています。"
published: true
comments: true
---

[前回](/セキュリティ/fortigate/ips/fortigate-ips-iis-dotnet-windows-signatures/)はIIS/.NET/Windows Webスタック対応シグネチャを紹介しました。第6回は、**Exchange・SharePoint・Confluence** など、企業の基幹グループウェア製品を狙った著名RCE/情報漏えい脆弱性への対応シグネチャです。

- リポジトリ: [tyis/fortigate-custom-ips-signatures](https://github.com/tyis/fortigate-custom-ips-signatures)
- 全文: [signatures/exchange-sharepoint-confluence.conf](https://github.com/tyis/fortigate-custom-ips-signatures/blob/main/signatures/exchange-sharepoint-confluence.conf)

## なぜグループウェア製品を優先するのか

Exchange・SharePoint・Confluenceといった製品は、一度侵害されると **社内メール・文書・認証情報等、被害範囲が全社に及ぶ** 高価値な標的です。また、こうした製品の重大脆弱性は公表直後から大規模なスキャン・悪用が観測される傾向が強く、パッチ適用までの時間が被害発生の有無を左右します。弊社ではこの種の脆弱性を優先度高く検知対象としています。

## 収録シグネチャ一覧（4件）

| タグ名 | 対象 | CVE | action |
|---|---|---|---|
| `Web.Exchange.ProxyShell.CVE-2021-34473` | Microsoft Exchange（ProxyShell） | CVE-2021-34473 | block |
| `Web.Exchange.ProxyLogon.Header.CVE-2021-26855` | Microsoft Exchange（ProxyLogon） | CVE-2021-26855 | block |
| `Web.SharePoint.ToolShell.CVE-2025-53770` | Microsoft SharePoint（ToolShell） | CVE-2025-53770 | block |
| `Web.Confluence.FileRead.CVE-2021-26085` | Atlassian Confluence | CVE-2021-26085 | block |

## シグネチャの読み方

### ProxyShell（CVE-2021-34473）

```
--pcre "/autodiscover[.]json[?](?:@|%40)/i"
```

Exchangeの自動構成用エンドポイント`autodiscover.json`に対して、`@`を使ったURL混乱（confusion）を仕掛けるProxyShellの特徴的なアクセスパターンを検知します。

### ProxyLogon（CVE-2021-26855）

```
--pcre "/(?:X-AnonResource-Backend|X-BEResource)[ \t]*:/i"
```

ProxyLogonの攻撃には`X-AnonResource-Backend`・`X-BEResource`という特徴的なHTTPヘッダーが使われます。ヘッダー名自体が一般的なWebアプリケーションでは出現しないため、**誤検知が極めて少ない** シグネチャです。

### ToolShell（CVE-2025-53770）

```
--pcre "/ToolPane[.]aspx[?][^ ]*DisplayMode=Edit[^ ]*a=(?:[/]|%2f)ToolPane[.]aspx|spinstall0[.]aspx/i"
```

2025年に公表されたSharePointの重大脆弱性です。編集モードのToolPaneエンドポイントへの不正なパラメータ操作、および攻撃者が設置する特徴的なWebシェル名`spinstall0.aspx`の両方を検知対象にしています。

## 導入時の注意

4件とも`action block`で運用しています。いずれも正規利用時には現れない特徴的な文字列・ヘッダー名を条件にしているため誤検知のリスクは低いですが、導入直後は`pass`（モニター）で一度ログを確認してから本番遮断に切り替えることをおすすめします。

## 弊社での運用について

グループウェア製品は社内外からアクセス可能な構成になっていることが多く、攻撃対象領域が広がりやすい製品群です。弊社ではこうした高価値標的に対して、脆弱性公表後は特に優先して検知シグネチャを整備しています。

## お問い合わせ

📍 **東洋インターネットサービス株式会社**: [https://www.tyis.co.jp/](https://www.tyis.co.jp/){:target="_blank"}

📧 **メール**: [info@tyis.co.jp](mailto:info@tyis.co.jp)

---

*次回は、Langflow・Vite・Reactなど、2025〜2026年に公表された最新CVEへの対応シグネチャを紹介します。*
