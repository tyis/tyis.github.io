---
title: "FortiGateカスタムIPSシグネチャ公開（1）：汎用Webシェル検知"
date: 2026-12-24 10:00:00 +0900
categories: [セキュリティ, FortiGate, IPS]
tags: [FortiGate, IPS, カスタムシグネチャ, F-SBID, Webシェル, WebShell, c99, WSO, php2shell]
description: "FortiGate向けに自社で作成・運用しているカスタムIPSシグネチャをGitHubで公開しました。第1回は、言語を問わず典型的なWebシェル（バックドア）のアップロード・実行パターンを検知する汎用シグネチャ7件を紹介します。"
excerpt: "個別のCVEではなく『Webシェルそのものの振る舞い』に着目した汎用シグネチャ群です。未知の侵入経路から設置されたバックドアでも検知できるのが特徴です。"
published: true
comments: true
---

弊社では、FortiGateの標準IPSシグネチャセットではカバーされていない攻撃パターンに対し、自社で検証したカスタムIPSシグネチャ（F-SBID）を作成・運用しています。このたび、そのシグネチャ群をGitHubで公開しました。

- リポジトリ: [tyis/fortigate-custom-ips-signatures](https://github.com/tyis/fortigate-custom-ips-signatures)

ブログでは、公開したシグネチャを目的別の9つの記事に分けて、背景と設計意図を解説していきます。第1回は **汎用Webシェル検知** です。

## なぜ「個別CVE」ではなく「汎用検知」なのか

弊社の他のシグネチャの多くは、特定のCVE（脆弱性番号）に紐づく侵入経路をピンポイントで検知するものです。一方で本記事のシグネチャ群は、**どの脆弱性から設置されたかを問わず、Webシェル（攻撃者が設置するバックドアスクリプト）に共通する特徴** を検知対象にしています。

Webシェルの設置経路（脆弱性）は日々新しく見つかりますが、設置された後のWebシェル自体の振る舞いや命名パターンには、長年変わらない「型」があります。個別CVE対応では防ぎきれない **未知の侵入経路** からの設置にも効く、という点が汎用シグネチャの強みです。

## 収録シグネチャ一覧

| タグ名 | 検知対象 | action |
|---|---|---|
| `WebShell.Generic.ASP.Upload` | ASP形式の`<%`〜`%>`インラインコードをボディに含むアップロード | block |
| `WebShell.WSO.POST.Structure` | 著名なWebシェル「WSO」特有のPOSTパラメータ構造（`p1=`/`p2=`/`p3=`等） | block |
| `WebShell.Generic.JSP.getRuntime.Header` | JSPの`Runtime.getRuntime().exec`呼び出しがHTTPヘッダーに現れるパターン | block |
| `WebShell.Generic.wget_http.POST` | POSTボディ内で`wget`と`http`が近接するダウンローダー型Webシェルの定型句 | block |
| `Web.WebShell.KnownName` | c99・c100・r57・wso・b374k等、著名Webシェルの既知ファイル名 | block |
| `PHP.php2shell.UploadProgress.Serialize` | `PHP_SESSION_UPLOAD_PROGRESS`＋シリアライズ形式（`\|O:`/`\|C:`）の組み合わせ | block |
| `PHP.php2shell.UploadProgress.CodeInj` | `PHP_SESSION_UPLOAD_PROGRESS`＋`filename=`＋`<?php`が近接するコード注入 | block |

全文は[signatures/webshell-detection.conf](https://github.com/tyis/fortigate-custom-ips-signatures/blob/main/signatures/webshell-detection.conf)で公開しています。

## 代表的なシグネチャの読み方

### 既知Webシェル名の検知（`Web.WebShell.KnownName`）

```
--pcre "/[/](?:c99|c100|r57|wso2?|b374k|indoxploit|alfashell|webshell|marijuana|ws0|x2300|priv8)[0-9]*[.](?:php[0-9]?|asp|aspx|jsp|phtml)(?![A-Za-z0-9_-])/i"
```

長年出回っている著名Webシェルのファイル名をURIパスから検知します。攻撃者が侵入後にツールをそのままの名前で設置するケースは今でも多く、**古典的ですが今も有効な検知** です。末尾の`(?![A-Za-z0-9_-])`は、`c99xxx.php`のような別ファイルへの誤爆を防ぐための否定先読みです。

### php2shellファミリー（`PHP.php2shell.UploadProgress.*`）

`PHP_SESSION_UPLOAD_PROGRESS`は、PHPのセッションアップロード進捗機能で使われる正規のフィールド名ですが、この仕組みを悪用したセッションファイル経由のコード注入手法（通称php2shell系）で頻出します。

```
--pattern "PHP_SESSION_UPLOAD_PROGRESS"; --context body;
--pcre "/filename=[^\r\n]{0,200}[|][OrC]:[0-9]+:/"; --context body;
```

正規のファイルアップロードではこのフィールドとシリアライズ形式（`|O:`等）が同時に現れることはまずないため、**誤検知が少なく実用的** なシグネチャです。

## 導入時の注意

本バンドルは全件`action block`（即時遮断）で運用していますが、これは弊社環境での検証に基づく設定です。ご自身の環境へ導入する際は、まず`action pass`（モニター）で一定期間様子を見てから、`block`へ切り替えることを推奨します。特に`WebShell.Generic.wget_http.POST`のように文字列の近接関係のみで判定するシグネチャは、アプリケーションによっては誤検知の余地があります。

```
config ips custom
    edit "Web.WebShell.KnownName"
        set signature "F-SBID( ... )"
        set status enable
        set log enable
        set action pass
    next
end
```

## 弊社での運用について

東洋インターネットサービスでは、データセンター・MSP運用の中で日々の攻撃トラフィックを観測し、標準シグネチャでカバーされていないパターンを見つけ次第カスタムシグネチャ化しています。本シリーズはその一部を公開するものです。

FortiGateの運用・チューニング、IPS/WAFによる仮想パッチ導入のご相談もお気軽にどうぞ。

## お問い合わせ

📍 **東洋インターネットサービス株式会社**: [https://www.tyis.co.jp/](https://www.tyis.co.jp/){:target="_blank"}

📧 **メール**: [info@tyis.co.jp](mailto:info@tyis.co.jp)

---

*次回は、WordPress・Drupal・ThinkPHP等、PHP/CMS製品の既知脆弱性に対応するシグネチャ群を紹介します。*
