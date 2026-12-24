---
title: "FortiGateカスタムIPSシグネチャ公開（9・最終回）：DBプロトコル直接悪用検知（MySQL/Redis/MSSQL）"
date: 2026-12-24 14:00:00 +0900
categories: [セキュリティ, FortiGate, IPS]
tags: [FortiGate, IPS, カスタムシグネチャ, F-SBID, MySQL, Redis, MSSQL, xp_cmdshell, FLUSHALL, SLAVEOF, UDF]
description: "FortiGateカスタムIPSシグネチャ公開シリーズ最終回。Webアプリ経由ではなくDBプロトコルへの直接接続で行われる破壊的・乗っ取り系コマンド（Redis FLUSHALL/SLAVEOF/MODULE LOAD、MySQL INTO OUTFILE/UDF/複製乗っ取り、MSSQL xp_cmdshell等）を検知する14件のシグネチャを紹介します。"
excerpt: "WebアプリのIPSプロファイルとは別に、DBサービス自体に適用するIPSセンサーを用意し、プロトコルレベルで破壊的コマンドを監視しています。"
published: true
comments: true
---

[前回](/セキュリティ/fortigate/ips/fortigate-ips-apache-cve-signatures/)はApache HTTP Server特化のCVE対応シグネチャを紹介しました。最終回となる第9回は、これまでのWebアプリケーション向けシグネチャとは性質が異なる、**DBプロトコルへの直接接続で行われる破壊的・乗っ取り系コマンド** を検知するシグネチャ群です。

- リポジトリ: [tyis/fortigate-custom-ips-signatures](https://github.com/tyis/fortigate-custom-ips-signatures)
- 全文: [signatures/db-protocol-abuse.conf](https://github.com/tyis/fortigate-custom-ips-signatures/blob/main/signatures/db-protocol-abuse.conf)

## Webアプリ向けとは何が違うのか

これまでの8回で紹介したシグネチャは、いずれも`--service HTTP`を指定し、HTTPリクエストのURI・ヘッダー・ボディを検査対象にしていました。一方、本記事のシグネチャは`--service`を指定せず、**MySQL（3306番等）やRedis（6379番等）のDBプロトコルそのもの** を検査対象にしています。

公開するDBサービスをお持ちの環境（レンタルDB、マネージドDBサービス提供等）で、Webアプリを経由せず直接DBポートへ到達できる通信がある場合に、プロトコルレベルで異常なコマンドを検知する目的で作成しました。

## 収録シグネチャ一覧（14件）

| タグ名 | 対象 | 検知コマンド | action |
|---|---|---|---|
| `DB.Redis.ConfigSet.DirDbfilename.Monitor` | Redis | `CONFIG SET dir/dbfilename`（RCE常套手段） | pass |
| `DB.Redis.SlaveOf.RogueMaster.Monitor` | Redis | `SLAVEOF`/`REPLICAOF`（不正レプリケーション乗っ取り） | pass |
| `DB.Redis.ModuleLoad.Monitor` | Redis | `MODULE LOAD`（悪意あるモジュール読み込み） | pass |
| `DB.Redis.LuaEscape.Monitor` | Redis | Luaサンドボックス脱出（`package.loadlib`等） | pass |
| `DB.Redis.FlushAll.Destructive.Monitor` | Redis | `FLUSHALL`/`FLUSHDB`（全データ破壊） | pass |
| `DB.Redis.Restore.Deserialize.Monitor` | Redis | `RESTORE`（デシリアライズ、CVE-2026-25243/25589関連） | pass |
| `DB.MySQL.IntoOutfile.Script.Monitor` | MySQL | `INTO OUTFILE`でのWebシェル設置 | pass |
| `DB.MySQL.UDF.Monitor` | MySQL | ユーザー定義関数（UDF）経由のコード実行 | pass |
| `DB.MySQL.LoadFile.SysPath.Monitor` | MySQL | `LOAD_FILE()`によるシステムファイル読み取り | pass |
| `DB.MySQL.ChangeMaster.RogueSource.Monitor` | MySQL | `CHANGE MASTER TO`（複製乗っ取り） | pass |
| `DB.MSSQL.XpCmdshell.Monitor` | MSSQL | `xp_cmdshell`（OSコマンド実行） | pass |
| `DB.MSSQL.OLEAutomation.Monitor` | MSSQL | `sp_OACreate`/`sp_OAMethod`（OLEオートメーション） | pass |
| `DB.MSSQL.XpRegDirFile.Monitor` | MSSQL | `xp_regread`/`xp_dirtree`等（レジストリ・ファイル操作） | pass |
| `DB.MSSQL.AddSrvRoleMember.Monitor` | MSSQL | `sp_addsrvrolemember`（権限昇格） | pass |

全件**意図的に`action pass`（モニター）** で運用しています。理由は後述します。

## 代表的なシグネチャの読み方

### Redis SLAVEOF乗っ取り

```
--pcre "/(?:slave|replica)of(?:[\x0d\x0a]+[$][0-9]+[\x0d\x0a]+|[ ]+)[0-9]/i"
```

Redisの`SLAVEOF`（新しいコマンド名は`REPLICAOF`）に外部ホストを指定させることで、攻撃者が用意した不正なマスターからレプリケーションを張らせ、RDBファイル経由で任意のファイルを書き込ませる手口を検知します。RESP（Redis Serialization Protocol）のバルク文字列形式（`$<長さ>\r\n`）とインラインコマンド形式の両方に対応しています。

### MySQL複製乗っ取り（`CHANGE MASTER TO`）

```
--pcre "/change[ ]+(?:master|replication[ ]+source)[ ]+to/i"
```

Redisの`SLAVEOF`と対称的な脅威として、MySQLにも同様の複製乗っ取りリスクがあります。`CHANGE MASTER TO`（MySQL 8.0.23以降の新名称`CHANGE REPLICATION SOURCE TO`も含む）で外部ホストを複製元に指定させる手口です。本シグネチャは2026年12月に弊社で新規作成したもので、既存の著名ルールセット（Suricata ET等）にも同等のシグネチャが存在しないことを確認した上で追加しました。

### MSSQL xp_cmdshell（UTF-16LEエンコード対応）

```
--pcre "/x\x00p\x00_\x00c\x00m\x00d\x00s\x00h\x00e\x00l\x00l\x00/i"
```

一見読みにくいパターンですが、これは文字化けではありません。MSSQLが使用するTDS（Tabular Data Stream）プロトコルは、T-SQL文字列をUTF-16LE（各文字が2バイト、ASCII範囲ではバイトの間に`\x00`が入る）で送信します。そのため`xp_cmdshell`という文字列は、ワイヤ上では`x\x00p\x00_\x00...`という形で流れます。**プロトコルの生バイト列を直接検査する場合は、アプリケーション層の文字コードを意識する必要がある** という、Webアプリ向けシグネチャとは異なる勘所です。

## なぜ全件モニターモードなのか

本バンドルのシグネチャは、いずれも「DBプロトコルの正規コマンドそのもの」を検知対象にしています。`SLAVEOF`や`xp_cmdshell`は、攻撃者だけでなく、**正規の運用（レプリケーション構成変更、DBA作業等）でも実行され得るコマンド** です。

そのため弊社では、これらを「DBサービスへの直接攻撃を自動遮断する」用途ではなく、「公開DBポートに対して、通常の業務では発生しないはずの直接コマンドが飛んでいないかを観測する」用途で運用しています。実際の運用では、本シグネチャの検知結果をSuricata＋自動ブロック（送信元IPの一時遮断）と組み合わせることで、検知から対処までを一体で行っています。

## 導入時の注意

- 正規のDB管理・レプリケーション構成変更作業を行う際は、作業元のIPアドレスからの通信で本シグネチャが多数ヒットすることを事前に認識しておいてください
- `block`に切り替える場合は、該当コマンドを正規利用する経路（社内DBA端末等）を除外した上で行うことを強く推奨します
- DBポートをインターネットに直接公開している構成そのものを見直すことが、根本的には最も有効な対策です

## おわりに

全9回にわたり、弊社が公開したFortiGateカスタムIPSシグネチャ76件を紹介してきました。Webシェル検知から始まり、PHP/CMS脆弱性、偵察検知、Log4Shell、Windows/IISスタック、エンタープライズ製品、最新CVE、Apache特化CVE、そして今回のDBプロトコル直接悪用検知まで、弊社の運用現場で実際に効果を確認してきたシグネチャです。

リポジトリは今後も更新を続けていく予定です。ぜひGitHubでウォッチ（Star）していただき、フィードバックもお待ちしております。

- リポジトリ: [tyis/fortigate-custom-ips-signatures](https://github.com/tyis/fortigate-custom-ips-signatures)

## 弊社での運用について

東洋インターネットサービスでは、データセンター・MSP運用で得た知見をもとに、FortiGateのIPS/ファイアウォール運用、Suricataによる侵入検知・自動遮断、Wazuhによるログ監視まで、一体的なセキュリティ運用を提供しています。「公開しているDBサービスの監視を強化したい」「自社向けのカスタムシグネチャを作ってほしい」といったご相談もお気軽にどうぞ。

## お問い合わせ

📍 **東洋インターネットサービス株式会社**: [https://www.tyis.co.jp/](https://www.tyis.co.jp/){:target="_blank"}

📧 **メール**: [info@tyis.co.jp](mailto:info@tyis.co.jp)
