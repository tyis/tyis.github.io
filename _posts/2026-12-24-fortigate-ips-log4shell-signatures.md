---
title: "FortiGateカスタムIPSシグネチャ公開（4）：Log4Shell検知"
date: 2026-12-24 11:30:00 +0900
categories: [セキュリティ, FortiGate, IPS]
tags: [FortiGate, IPS, カスタムシグネチャ, F-SBID, Log4Shell, CVE-2021-44228, Log4j, JNDI]
description: "FortiGateカスタムIPSシグネチャ公開シリーズ第4回。2021年に世界中を揺るがしたLog4Shell（CVE-2021-44228）のJNDIルックアップパターンを、URI・HTTPヘッダー・リクエストボディの3箇所で検知するシグネチャ3件を紹介します。"
excerpt: "公表から数年経った今も攻撃観測が続くLog4Shell。侵入経路が多岐にわたるため、URI・ヘッダー・ボディの3箇所を網羅して検知します。"
published: true
comments: true
---

[前回](/セキュリティ/fortigate/ips/fortigate-ips-recon-scanning-signatures/)は偵察・スキャニング検知シグネチャを紹介しました。第4回は、2021年末に公表され世界中のシステムに影響を与えた **Log4Shell（CVE-2021-44228）** の検知シグネチャです。

- リポジトリ: [tyis/fortigate-custom-ips-signatures](https://github.com/tyis/fortigate-custom-ips-signatures)
- 全文: [signatures/log4shell.conf](https://github.com/tyis/fortigate-custom-ips-signatures/blob/main/signatures/log4shell.conf)

## なぜ今もLog4Shellなのか

Log4Shellは公表から数年が経過していますが、**今も攻撃観測が続く現役の脆弱性** です。理由は単純で、Javaアプリケーションの依存関係に埋め込まれたLog4jは、開発元が意識しないまま長期間残り続けるためです。スキャナーによる無差別な攻撃試行が今も継続的に観測されており、「古い脆弱性だから検知不要」とは言えない代表例です。

## 収録シグネチャ一覧（3件）

| タグ名 | 検知箇所 | action |
|---|---|---|
| `Web.Log4Shell.URI` | リクエストURI | block |
| `Web.Log4Shell.Header` | HTTPヘッダー全般 | block |
| `Web.Log4Shell.Body` | リクエストボディ | block |

## シグネチャの読み方

3件とも検知パターンは共通で、検査箇所（`--context`）のみが異なります。

```
--pcre "/(?:[$]|%24)(?:[{]|%7b)jndi:(?:ldaps?|rmi|dns|iiop|nis|corba|https?)/i"
```

Log4Shellの攻撃文字列`${jndi:ldap://...}`の核心部分である`${jndi:`を、URLエンコード表記（`%24%7bjndi:`等）も含めて検知します。対応プロトコルは`ldap`/`ldaps`/`rmi`/`dns`/`iiop`/`nis`/`corba`/`http`/`https`の9種類で、報告されている攻撃パターンをほぼ網羅しています。

Log4Shellの侵入経路はHTTPリクエストのあらゆる箇所（User-Agent、X-Forwarded-For、Refererなどの任意のヘッダー、JSONボディ内の値等）に及ぶため、**URI・ヘッダー・ボディの3箇所に分けて検知する** ことで、どの経路から送り込まれても検知できるようにしています。

## 導入時の注意

3件とも`action block`で運用しています。正規のアプリケーションで`${jndi:`という文字列パターンが現れることは通常なく、誤検知のリスクは低いシグネチャです。ただし、JNDIルックアップ文字列を扱う独自の文字列処理・テンプレートエンジンを持つアプリケーションがある場合は、導入前の確認を推奨します。

## 弊社での運用について

公表から時間が経った脆弱性であっても、依存関係の奥深くに残り続けるコンポーネントの脆弱性は、継続的な検知対象として運用し続ける必要があります。弊社では新規の脆弱性対応と並行して、こうした「息の長い」脆弱性への対応も継続しています。

## お問い合わせ

📍 **東洋インターネットサービス株式会社**: [https://www.tyis.co.jp/](https://www.tyis.co.jp/){:target="_blank"}

📧 **メール**: [info@tyis.co.jp](mailto:info@tyis.co.jp)

---

*次回は、IIS/.NET/WindowsのWebスタックに特化したシグネチャ群を紹介します。*
