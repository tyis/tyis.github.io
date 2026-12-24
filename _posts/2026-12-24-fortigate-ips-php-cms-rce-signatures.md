---
title: "FortiGateカスタムIPSシグネチャ公開（2）：PHP/CMS脆弱性対応"
date: 2026-12-24 10:30:00 +0900
categories: [セキュリティ, FortiGate, IPS]
tags: [FortiGate, IPS, カスタムシグネチャ, F-SBID, WordPress, Drupal, Joomla, ThinkPHP, Laravel, Magento, Roundcube, CVE]
description: "FortiGateカスタムIPSシグネチャ公開シリーズ第2回。WordPress・Drupal・Joomla・ThinkPHP・Laravel・Magento・Roundcubeなど主要PHP/CMS製品の既知RCE脆弱性に対応する17件のシグネチャを紹介します。"
excerpt: "PHP/CMS製品は世界のWebサイトの大半を占める一方、脆弱性の公表から実際の攻撃観測までの時間が非常に短いのが特徴です。侵入経路が判明しているCVEに絞って、ピンポイントで遮断します。"
published: true
comments: true
---

[前回](/セキュリティ/fortigate/ips/fortigate-ips-webshell-detection-signatures/)は汎用Webシェル検知シグネチャを紹介しました。第2回は、WordPress・Drupal・Joomla・ThinkPHP・Laravel・Magento・Roundcubeなど、主要PHP/CMS製品の **既知RCE（リモートコード実行）脆弱性** に対応するシグネチャ群です。

- リポジトリ: [tyis/fortigate-custom-ips-signatures](https://github.com/tyis/fortigate-custom-ips-signatures)
- 全文: [signatures/php-cms-rce.conf](https://github.com/tyis/fortigate-custom-ips-signatures/blob/main/signatures/php-cms-rce.conf)

## 収録シグネチャ一覧（17件）

| タグ名 | 対象 | CVE | action |
|---|---|---|---|
| `PHP.vBulletin2Shell.ObjInj.CVE-2026-137330` | vBulletin | CVE-2026-137330 | block |
| `PHP.CGI.ArgInjection.CVE-2024-4577` | PHP-CGI（Windows） | CVE-2024-4577 | block |
| `PHP.Wrapper.Include.URI` | PHPストリームラッパー経由LFI/RFI | — | block |
| `PHP.PHPUnit.EvalStdin.CVE-2017-9841` | PHPUnit | CVE-2017-9841 | block |
| `PHP.Dompdf.RFI.input_file` | Dompdf | — | block |
| `PHP.Laravel.Ignition.RCE.CVE-2021-3129` | Laravel Ignition | CVE-2021-3129 | block |
| `PHP.WP.GravitySMTP.InfoLeak.CVE-2026-4020` | WordPress GravitySMTPプラグイン | CVE-2026-4020 | block |
| `Web.PHP.WPUploads.ExecFile` | WordPress `wp-content/uploads`内PHP実行 | — | block |
| `Web.PHP.FuncInjection.URI` | 危険関数（eval等）のURIパラメータ注入 | — | block |
| `Web.Drupal.Drupalgeddon2.Body.CVE-2018-7600` | Drupal（Drupalgeddon2） | CVE-2018-7600 | block |
| `Web.Drupal.Drupalgeddon2.URI.CVE-2018-7600` | Drupal（Drupalgeddon2） | CVE-2018-7600 | block |
| `Web.ThinkPHP.Captcha.RCE` | ThinkPHP | — | block |
| `Web.ThinkPHP.Namespace.URI` | ThinkPHP | — | block |
| `Web.Joomla.ConfigLeak.CVE-2023-23752` | Joomla | CVE-2023-23752 | block |
| `Web.Magento.CosmicSting.CVE-2024-34102` | Magento（CosmicSting） | CVE-2024-34102 | block |
| `Web.Roundcube.Upload.CVE-2025-49113` | Roundcube | CVE-2025-49113 | block |
| `PHP.ThinkPHP.RCE.invokefunction` | ThinkPHP（旧来型RCE） | — | block |

## 代表的なシグネチャの読み方

### Drupalgeddon2（CVE-2018-7600）

```
--pcre "/(?:[#]|%23)(?:post_render|pre_render|lazy_builder|access_callback)/i"
```

公表から7年以上経った脆弱性ですが、**今も攻撃観測が続いている** 定番CVEです。Drupalのフォーム処理で`#`から始まるキー（`#post_render`等）にコールバック関数を仕込むことでRCEに至る手口を、URIとボディの両方で検知するよう2つのシグネチャに分けています。

### Magento CosmicSting（CVE-2024-34102）

```
--pattern "/rest/"; --context uri;
--pattern "guest-carts"; --context uri;
--pattern "ENTITY"; --context body;
```

XXE（XML外部実体参照）を利用してRCEに繋がる脆弱性です。REST APIの`guest-carts`エンドポイントへのリクエストで、XMLボディ内に`ENTITY`宣言が含まれるという3条件の組み合わせで判定し、通常のカート操作との誤検知を避けています。

### Roundcube（CVE-2025-49113）

```
--pcre "/_from=edit-(?:!|%21)/i"
```

webmailソフトウェアRoundcubeの既知RCEです。パラメータ`_from`に特定の文字列パターンが現れるかという非常にシンプルな条件ですが、実際の攻撃コードの特徴を的確に捉えています。

## 導入時の注意

本バンドルは全件`action block`で運用していますが、`Web.PHP.FuncInjection.URI`のように **汎用的な関数注入パターン** を検知するシグネチャは、特殊なクエリパラメータを使う自社アプリで誤検知する可能性があります。導入前に`action pass`（モニター）で一定期間運用し、正規トラフィックへの影響がないか確認することを推奨します。

## 弊社での運用について

多くのWebサイトがPHPベースのCMS（WordPress等）で構築されている一方、脆弱性公表から実際の攻撃観測までの時間は年々短くなっています。弊社では観測した攻撃パターンをもとに、侵入経路が明確なCVEから優先してシグネチャ化しています。

FortiGateの運用・チューニング、CMSの脆弱性対応に関するご相談もお気軽にどうぞ。

## お問い合わせ

📍 **東洋インターネットサービス株式会社**: [https://www.tyis.co.jp/](https://www.tyis.co.jp/){:target="_blank"}

📧 **メール**: [info@tyis.co.jp](mailto:info@tyis.co.jp)

---

*次回は、既知スキャナーや機密ファイル探索など、攻撃準備段階の偵察行動を検知するシグネチャ群を紹介します。*
