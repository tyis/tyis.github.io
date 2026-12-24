---
title: "FortiGateカスタムIPSシグネチャ公開（7）：最新CVE対応（AI開発ツール・JSフレームワーク等）"
date: 2026-12-24 13:00:00 +0900
categories: [セキュリティ, FortiGate, IPS]
tags: [FortiGate, IPS, カスタムシグネチャ, F-SBID, Langflow, Vite, React, CVE-2026-0768, CVE-2026-140097, CVE-2025-55182]
description: "FortiGateカスタムIPSシグネチャ公開シリーズ第7回。AI開発フレームワークLangflow、ビルドツールVite、Reactエコシステムなど、2025〜2026年に公表された比較的新しい重大RCE脆弱性に対応する5件のシグネチャを紹介します。"
excerpt: "AI開発ブームに伴い、Langflowのような新興フレームワークが急速に普及する一方、セキュリティレビューが追いついていないケースが目立ちます。公表直後の脆弱性ほど、シグネチャの整備を急いでいます。"
published: true
comments: true
---

[前回](/セキュリティ/fortigate/ips/fortigate-ips-exchange-sharepoint-confluence-signatures/)はExchange/SharePoint/Confluenceエンタープライズ製品対応シグネチャを紹介しました。第7回は、**2025〜2026年に公表された比較的新しい製品の重大脆弱性** に対応するシグネチャ群です。

- リポジトリ: [tyis/fortigate-custom-ips-signatures](https://github.com/tyis/fortigate-custom-ips-signatures)
- 全文: [signatures/ai-devtools-rce.conf](https://github.com/tyis/fortigate-custom-ips-signatures/blob/main/signatures/ai-devtools-rce.conf)

## 新興ツールほど対応が急がれる理由

AI開発ブームに伴い、Langflowのような新興のAI開発フレームワークが急速に普及しています。こうした新しいツールは機能追加のスピードが速い一方、セキュリティレビューの蓄積が従来製品ほど進んでおらず、重大なRCE脆弱性が立て続けに見つかる傾向があります。公表から実際の悪用までの期間も短いため、弊社では公表直後から優先してシグネチャ化を進めています。

## 収録シグネチャ一覧（5件）

| タグ名 | 対象 | CVE | action |
|---|---|---|---|
| `Web.Langflow.ValidateCode.RCE.CVE-2026-0768` | Langflow（AI開発フレームワーク） | CVE-2026-0768 | block |
| `Web.Langflow.FileUpload.Traversal` | Langflow | — | block |
| `Web.Langflow.AutoLogin.CVE-2026-9198` | Langflow | CVE-2026-9198 | block |
| `Web.Vite.VirtualModule.CVE-2026-140097` | Vite（フロントエンドビルドツール） | CVE-2026-140097 | block |
| `Web.React2Shell.CVE-2025-55182` | Reactエコシステム | CVE-2025-55182 | block |

## 代表的なシグネチャの読み方

### Langflow ValidateCode RCE（CVE-2026-0768）

```
--pattern "/api/v1/validate/code"; --context uri;
--pattern "exec("; --context body;
```

LangflowのAPIエンドポイント`/api/v1/validate/code`は、ユーザーが入力したPythonコードを検証する機能ですが、ここに`exec(`を含むコードを送り込むことでサーバー側で任意コード実行に至ります。同一リクエスト内でエンドポイントと危険関数呼び出しの両方が揃った場合のみマッチする構成です。

### Vite VirtualModule（CVE-2026-140097）

```
--pcre "/__vite-(?:browser-external|optional-peer-dep)(?::|%3a)[^?]*(?:[$][{]|%24%7b|%60|%22|%27|%5c|%7d|[\x60\x7d\x22\x27\x5c])/i"
```

Viteの仮想モジュール機構（`__vite-browser-external`等）のモジュールID解決処理に、テンプレートリテラルやクォート文字を混入させることでコード実行に至る脆弱性です。開発サーバー（`vite dev`）を外部公開している場合に特にリスクが高まります。

### React2Shell（CVE-2025-55182）

```
--pcre "/_prefix.{0,4000}_formData.{0,4000}[$][0-9a-f]+:(__proto__|constructor|Module):/s"
```

Reactのサーバーサイドレンダリング周辺で報告されたプロトタイプ汚染系の脆弱性です。`_prefix`と`_formData`という2つのキーワードの間に、`__proto__`・`constructor`・`Module`といった危険なプロパティ名が現れるかを検知します。`{0,4000}`という広い距離許容は、実際の攻撃ペイロードの構造上の特徴を踏まえたものです。

## 導入時の注意

5件とも`action block`で運用していますが、新興ツール・最新CVEであるがゆえに、実環境での誤検知事例がまだ十分に蓄積されていません。導入時は`action pass`（モニター）から開始し、一定期間の観測を経てから`block`へ切り替えることを特に強く推奨します。

## 弊社での運用について

弊社では脆弱性情報の公表を継続的に監視し、特に影響範囲が広く実証コードが出回りやすい新興ツールの脆弱性については、優先的にシグネチャを整備しています。

## お問い合わせ

📍 **東洋インターネットサービス株式会社**: [https://www.tyis.co.jp/](https://www.tyis.co.jp/){:target="_blank"}

📧 **メール**: [info@tyis.co.jp](mailto:info@tyis.co.jp)

---

*次回は、Apache HTTP Serverに特化したCVE対応シグネチャ群を紹介します。*
