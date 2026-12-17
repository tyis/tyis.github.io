---
title: "PHP 7.4.33-34をCentOS 7でビルドする ― 12月17日のセキュリティリリース15件とel7で止まる2つの罠"
date: 2026-12-18 05:00:00 +0900
categories: [セキュリティ, サーバー運用, PHP]
tags: [PHP, 脆弱性, CVE-2026-128988, CVE-2026-151070, CentOS 7, Remi, RPMビルド, サーバー運用]
description: "2026年12月17日にPHP 8.2〜8.6のセキュリティリリース（CVE 15件）が公開され、Remiは7.4.33-34でバックポートしました。ただしEL8/EL9向けのみで、CentOS 7（el7）向けは提供されません。-33の手順では2か所で止まります。C99構文によるコンパイルエラーと、Remiリポジトリのリダイレクトです。対処と検証結果をまとめます。"
excerpt: "-33のスクリプトのままでは、-34はビルドできません。CVE-2026-128988の修正がC99構文を使っていてEL7のgcc 4.8でコンパイルエラーになること、remi-safeリポジトリが302を返してEL7のyumが辿れないこと。この2点の原因と対処、テスト結果を公開します。"
published: true
comments: true
---

2026年12月17日、PHPプロジェクトは **PHP 8.2.37 / 8.3.38 / 8.4.29 / 8.5.14 / 8.6.1** をセキュリティリリースとして公開しました。事前予告（12月16日）では、サポート中の全バージョンに影響する脆弱性を修正し、最高深刻度は **CRITICAL** とされていました。CRITICALの問題は、非標準の設定や珍しい構成でのみ該当するとの注記があります。

PHP 7.4は公式サポートが終了しており、このリリースの対象外です。一方、Remiは7.4.33向けに **-34** を公開しました（changelogの日付は12月15日）。ただし提供されるのは **EL8 / EL9 向けのみ** で、CentOS 7（el7）向けのバイナリはありません。el7向けのRemi PHP 7.4は、2024年6月の7.4.33-15が最後です。

当社では-34をCentOS 7でビルドし、検証まで終えました。ビルドスクリプトと成果物（RPM一式）はGitHubで公開しています。

- リポジトリ: [tyis/php74-el7-build](https://github.com/tyis/php74-el7-build)
- 成果物: [Releases v7.4.33-34](https://github.com/tyis/php74-el7-build/releases/tag/v7.4.33-34)

手順の全体像は[-33のビルド記録](https://blog.tyis.co.jp/%E3%82%BB%E3%82%AD%E3%83%A5%E3%83%AA%E3%83%86%E3%82%A3/%E3%82%B5%E3%83%BC%E3%83%90%E3%83%BC%E9%81%8B%E7%94%A8/php/php74-33-33-centos7-build-guide/)と共通ですが、本記事だけでもビルドできるよう、最小手順を後述します。本記事では、-34で変わった点とつまずいた箇所を中心にまとめます。

## まず結論

| 質問 | 回答 |
|------|------|
| el7で7.4.33-34にyum更新できるか | **できません。** el7向けバイナリが提供されていません |
| -33のスクリプトはそのまま使えるか | **使えません。** 2か所で止まります |
| 追加のspec修正は何か | `CFLAGS` に `-std=gnu99` を追加します（-33の4か所に加えて1種類） |
| 追加の環境修正は何か | remi-safeリポジトリを `mirror.netone.nl` へ直接向けます |
| 公式の15件はすべて入っているか | **13件**が -34 のspec changelogに入っています（8.x全体は15件）。残る2件は7.4に該当しない可能性が高いものです（後述） |
| テスト結果は | `%check` で **パス9,122件／失敗0件** |
| php-pgsqlを使う場合に `libpq5` への切り替えは必要か | **必要です。** `yum swap postgresql-libs libpq5`（-33と同じ。pgsqlを使わなければ不要） |

## -34に入っている修正

7.4.33-34のRPM changelogに記載されているCVEは次の13件です。ほかにSOAPのXMLDSIGスキーマ取り込み時のクラッシュ修正（CVE番号なし）も含まれます。

| コンポーネント | CVE | 内容 |
|---|---|---|
| Apache（mod_php） | CVE-2026-151113 | 内部リダイレクト中のuse-after-free |
| Apache（mod_php） | CVE-2026-150630 | 読み込まれたスクリプトの中断後のメモリ破壊 |
| Core | CVE-2024-8928 | 中断されたリクエストの一時ファイルでディスクが埋まる |
| Date | CVE-2026-150739 | `DateTimeZone::getTransitions()` の無限ループ（DoS） |
| FPM | CVE-2026-150387 | ステータスページのXSS |
| MySQLnd | CVE-2026-151070 | gb18030文字セットでのエスケープ回避（SQLインジェクション） |
| MySQLnd | CVE-2026-151083 | パケットの境界外読み取り |
| Opcache | CVE-2026-150690 | 共有キャッシュのtype confusion |
| PDO_Firebird | CVE-2026-151112 | 未初期化メモリの返却 |
| Session | CVE-2026-150728 | strictモードでのパス存在の漏えい |
| SOAP | CVE-2026-151055 / CVE-2026-151056 | WSDL処理中のクラッシュ |
| Standard | CVE-2026-128988 | レガシー文字セットでのシェルエスケープ回避（コマンドインジェクション） |

公式の15件のうち、含まれていないのは次の2件です。

- **CVE-2026-150691**（Opcache JIT）: PHP 7.4にはJITがありません
- **CVE-2026-150185**（Standard、ZTSビルドで発生）: 本ビルドはNTSです

いずれもRemiが除外の理由を明記しているわけではなく、上記は当社の推測です。

CRITICALがどのCVEなのかは、公式の公開ページには記載がありません。事前予告の文面を踏まえると、コマンドインジェクション（CVE-2026-128988）やSQLインジェクション（CVE-2026-151070）が候補ですが、いずれも特定の文字セットを使う場合に限られます。該当するかどうかは、自環境の設定を確認してください。

## 罠1：CVE-2026-128988の修正がC99構文で、EL7のgccでは通らない

-33のスクリプトをSRPMの名前だけ変えて実行すると、コンパイルの途中で次のエラーになります。

```text
ext/standard/exec.c: In function 'php_escape_shell_mb_has_syntax':
ext/standard/exec.c:287:2: error: 'for' loop initial declarations are only allowed in C99 mode
  for (int i = 0; i < len; i++) {
  ^
ext/standard/exec.c:287:2: note: use option -std=c99 or -std=gnu99 to compile your code
```

-34に取り込まれたCVE-2026-128988の修正が、`for (int i = ...)` というC99の書き方を使っています。EL7のgcc 4.8は既定がgnu90のため、コンパイルできません。

対処はCFLAGSに `-std=gnu99` を足すことです。ただし、次の方法は **うまくいきませんでした**。

- `~/.rpmmacros` で `%optflags` を再定義する: EL7のrpmは `optflags` を `rpmrc` で定義しており、この上書きは実際のコンパイルに反映されませんでした。さらに、`rpm --eval` で展開した値にはハードニング用の `-specs=...redhat-hardened-cc1` が含まれず、仮に効いてもセキュリティ強化のオプションを落としてしまいます

そこで、specの `CFLAGS=` の行に直接追記します。ハードニングのオプションはそのまま残ります。

```bash
sed -i -E '/^CFLAGS=\$\(echo \$RPM_OPT_FLAGS/ s/-Wno-pointer-sign/-Wno-pointer-sign -std=gnu99/' php74.spec
```

差分は次のとおりです（`php74-7.4.33-34.spec.diff` に全文があります）。

```diff
-CFLAGS=$(echo $RPM_OPT_FLAGS -fno-strict-aliasing -Wno-pointer-sign | sed 's/-mstackrealign//')
+CFLAGS=$(echo $RPM_OPT_FLAGS -fno-strict-aliasing -Wno-pointer-sign -std=gnu99 | sed 's/-mstackrealign//')
```

この変更でコンパイル方言が変わるため、動作への影響は `%check` の結果で確認しました（後述）。

## 罠2：remi-safeリポジトリが302を返し、EL7のyumが辿れない

ビルド用の依存パッケージ（libzipなど）を取得するremi-safeリポジトリが、ビルド時点（2026年12月17日）では次のようにリダイレクトを返していました。

```text
$ curl -sI https://rpms.remirepo.net/enterprise/7/safe/x86_64/repodata/repomd.xml
HTTP/2 302
location: https://mirror.netone.nl/remi/enterprise/7/safe/x86_64/repodata/repomd.xml
```

CentOS 7コンテナ内のyumではこのリダイレクトを辿れず、`yum-builddep` の前の段階で次のエラーになります。

```text
failure: repodata/repomd.xml from remi-safe: [Errno 256] No more mirrors to try.
https://rpms.remirepo.net/enterprise/7/safe/x86_64/repodata/repomd.xml: [Errno 14] HTTPS Error 302 - Found
```

リダイレクト先のミラーは、CentOS 7コンテナからも直接アクセスできます（200を返すことを確認しました）。`baseurl` をミラーに直接向けます。

```bash
sed -i -e '/^mirrorlist=/d' \
       -e 's|^#baseurl=http://rpms.remirepo.net/enterprise/7/safe/$basearch/|baseurl=https://mirror.netone.nl/remi/enterprise/7/safe/$basearch/|' \
       /etc/yum.repos.d/remi-safe.repo
```

SRPM（`https://rpms.remirepo.net/SRPMS/php-7.4.33-34.remi.src.rpm`）の取得は、リダイレクトされず200で直接届くため、変更は不要です。

この2点以外は-33と同じです（`with_libgd` の無効化、`oniguruma-devel` への置き換え、ICU要件の削除、`libpq5-devel` とPGDGリポジトリの追加）。

## ビルドと検証の結果

GitHubリポジトリの `build-7.4.33-34.sh` を、Dockerの `centos:7` コンテナでそのまま実行できます。最小手順は次のとおりです（root権限、ネットワーク接続、空きディスク約10GBが必要で、所要時間は約1時間です）。

```bash
# ホスト側
docker run -it --name php74build centos:7

# コンテナ内
curl -LO https://raw.githubusercontent.com/tyis/php74-el7-build/main/build-7.4.33-34.sh
chmod +x build-7.4.33-34.sh
./build-7.4.33-34.sh
```

完了すると、RPMが `~/rpmbuild/RPMS/x86_64/` に出力されます。ホスト側へ取り出す場合は、別ターミナルから `docker cp php74build:/root/rpmbuild/RPMS ./RPMS` を実行してください。環境準備やEL7向け調整の詳細は、リポジトリのREADMEにまとめています。

- 成果物：x86_64 RPM **35個** ＋ SRPM（SHA256は `SHA256SUMS-7.4.33-34.txt`）
- テストスイート（`%check`）：総数16,024件／**パス9,122件／失敗0件**／期待された失敗41件／スキップ6,861件
  - -33で1件失敗していた `disk_free_space` も、今回は失敗として出ませんでした（実行環境に依存するテストです）
- クリーンなCentOS 7.9環境へのインストール検証（`verify-7.4.33-34.sh`）：
  - `php -v` → `PHP 7.4.33 (cli) (built: Dec 17 2026 15:07:16) ( NTS )`
  - `php-fpm -t` → `configuration file /etc/php-fpm.conf test is successful`
  - mbstring、mysqlnd、gd、intl、soap、sodium、json、OPcacheが読み込まれることを確認
  - RPMのchangelogに、上記13件のCVE番号が含まれることを確認

### php-pgsqlを使う場合の注意（-33と同じ）

-34のpgsql拡張もPGDGのlibpq（15系）でビルドされるため、CentOS 7標準の `postgresql-libs`（9.2）では次のエラーでロードできません。

```text
PHP Warning: PHP Startup: Unable to load dynamic library 'pgsql'
(... /usr/lib64/php/modules/pgsql.so: undefined symbol: lo_truncate64)
```

php-pgsqlを使う環境では、PGDGの `libpq5` へ切り替えてください。切り替え後は、起動時の警告が0件になり、pgsql / pdo_pgsqlが読み込まれることを確認しました。

```bash
yum swap postgresql-libs libpq5
```

## 適用前の注意

- **本番へそのまま入れないでください。** クリーン環境でのインストール検証と、ロールバック手段（旧RPMの退避、`rpmdb` のバックアップ）を用意してから適用してください
- **更新範囲は小さくありません。** 以前のリビジョンから上げる場合、php系パッケージ全体が置き換わります。変更前後で `php -m` の差分と、アプリの動作確認を行ってください
- **gb18030やレガシー文字セットを使っていない環境では、CVE-2026-151070 / CVE-2026-128988 の影響は限定的です。** それでも他の11件はそのまま該当し得ます

## この対応の位置づけ

PHP 7.4がEOLである事実は、-34に更新しても変わりません。公式の修正は8.2以降にしか提供されず、7.4向けはRemiのバックポートに依存しています。自前ビルドは移行までの時間を稼ぐための手段であり、最終的にはサポート中のOS・PHPへの移行計画とセットで進めることをお勧めします。

CentOS 7（el7）はOS自体もサポートが終了しています。Remiのバックポートは7.2／7.3向けにも公開されていますが（いずれもEL8/EL9向け）、5.6向けは2026年7月以降更新がありません。古いバージョンを使い続ける場合は、バージョンごとにバックポートの有無を確認したうえで、自前ビルドか移行かを検討してください。

---

PHP・サーバーの脆弱性対応や、サポート終了環境からの移行でお困りの場合は、[東洋インターネットサービス株式会社](https://www.tyis.co.jp/)までご相談ください。現行環境の調査から、緩和策の適用、移行計画の策定まで対応いたします。
