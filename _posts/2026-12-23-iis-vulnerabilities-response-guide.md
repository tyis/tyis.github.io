---
title: "IIS脆弱性対応ガイド：NemesIISほか3件をWindows Serverバージョン別に点検・暫定対応・完全対応・WAF対応まで整理"
date: 2026-12-23 00:30:00 +0900
categories: [セキュリティ, サーバー運用, Windows]
tags: [IIS, Windows Server, 脆弱性, CVE-2026-142748, CVE-2026-105519, CVE-2026-145705, NemesIIS, ASP.NET, WAF, セキュリティ]
description: "2026年12月に公表され実際に悪用が確認されているIIS関連脆弱性3件（NemesIIS CVE-2026-142748、CVE-2026-105519、IIS2Bleed CVE-2026-145705）について、点検スクリプト、サーバー設定による暫定対応、完全対応、WAF対応をWindows Server 2008 R2から2025までバージョン別に整理しました。"
excerpt: "IISの脆弱性は1件ではなく3件が同時に悪用されています。点検スクリプトの実行方法と結果の読み方、バージョン別の暫定対応・完全対応・WAF対応を運用担当者向けにまとめます。"
published: true
comments: true
---

2026年12月、Microsoft IISおよびASP.NET（.NET Framework）に関する重大な脆弱性が相次いで公表され、いずれも**実際に悪用されていることが確認**されています。自己伝播型ワームによる攻撃も報告されており、インターネットに公開されたIISサーバーは早急な点検が必要です。

本記事では、運用担当者の方がそのまま対応を進められるよう、次の順で整理します。

1. 点検スクリプト（全バージョン共通、読み取り専用）と結果の読み方
2. サーバー設定による暫定対応
3. 完全対応（修正プログラム適用、または移行）
4. WAFによる対応

なお、本記事は一般的な対応ガイドであり、特定のお客様環境の情報を含むものではありません。

## 脆弱性の概要（3件）

| CVE | 通称 | 深刻度 | 内容 | 主な前提条件 |
|-----|------|--------|------|--------------|
| CVE-2026-142748 | NemesIIS | CVSS 9.8 | ASP.NETのランタイムコンパイル過程へのコード注入。認証なしでリモートコード実行 | IIS上でクラシックASP.NET（.NET Framework 3.5 / 4.6.2〜4.8.1）が有効 |
| CVE-2026-105519 | ― | CVSS 8.1 | IISのパス等価性処理の不備によるアクセス制限の回避。条件により情報漏えい〜コード実行 | Forms認証またはURLベースの認可規則を使用 |
| CVE-2026-145705 | IIS2Bleed | CVSS 7.5 | HTTP.sysの範囲外読み取り。`web.config`漏えいにつながる場合がある | HTTP/2またはHTTP/3がIISに到達（Server 2019以降） |

注意点は、**修正プログラムが2種類ある**ことです。NemesIISは2026年12月8日の.NET Frameworkセキュリティ更新、CVE-2026-105519とIIS2Bleedは12月10日のWindows緊急更新で修正されます。片方だけでは不十分で、適用後はIIS再起動ではなく**サーバー自体の再起動**が必要です。

また、独自のASP.NETアプリケーションがなくても、IISとASP.NET機能が有効なだけでNemesIISの対象になり得ます。Exchange、SharePoint、WSUS、RD Web Accessなど内部でIISを使うサーバーも点検対象です。

## 1. 点検スクリプト（全バージョン共通）

Windows Server 2008 R2から2025まで同じスクリプトで点検できます。読み取り専用で、設定変更は行わず、秘密情報（machineKeyの値など）も出力しません。

- ダウンロード: [iis-vuln-check-202612.ps1](https://raw.githubusercontent.com/tyis/iis-vuln-check/main/iis-vuln-check-202612.ps1){:target="_blank"}
- ソース確認・使い方（GitHub）: [tyis/iis-vuln-check](https://github.com/tyis/iis-vuln-check){:target="_blank"}

管理者権限のPowerShellで実行します。

```powershell
powershell -ExecutionPolicy Bypass -File .\iis-vuln-check-202612.ps1
```

実行すると、同じフォルダに `iis-vuln-check-<ホスト名>-<日時>.txt` が出力されます。

### 結果の読み方

レポート冒頭の `[VERDICT]` セクションが判定サマリーです。CVEごとに次のいずれかが表示されます。

| 表示 | 意味 | 次のアクション |
|------|------|----------------|
| `PATCHED` | 対象KBがインストール済み | 再起動待ち（`RebootPending: True`）なら再起動を完了させる |
| `EXPOSED` | 対象であり未修正 | 本記事のバージョン別「完全対応」を実施。すぐにできない場合は「暫定対応」＋「WAF対応」 |
| `AT RISK` | CVE-2026-105519の前提条件（Forms認証＋認可規則）あり | Windows緊急更新を優先。固定machineKeyがある場合は漏えい時の影響が大きい |
| `MITIGATED BY CONFIG` | 設定で攻撃経路は塞がれている | それでも修正プログラム適用と再起動を行う |
| `LOW` / `LOWER` | 前提条件が見当たらない | 詳細セクションでサイト構成と一致するか確認（`inetpub`以外のルートは手動確認） |
| `NOT APPLICABLE` | そのバージョンでは該当しない（IIS2Bleed） | 対応不要 |

詳細セクションでは、OSビルド、IISバージョン、アプリケーションプールの.NETランタイム（v2.0 / v4.0）、各 `web.config` の `targetFramework`・legacy path handling・Forms認証・machineKey有無、2026年12月8日以降に更新された `.aspx` ファイル、スケジュールタスク、`w3wp.exe` の子プロセスを確認できます。`w3wp.exe` が `vbc.exe` や `cmd.exe`、PowerShellを起動した痕跡、`WinDefUpd` のような見覚えのないタスク、新規の `.aspx` ファイルがあれば、侵害の可能性として調査してください。

## 2. サーバー設定による暫定対応（共通）

修正プログラムをすぐに適用できない場合の暫定措置です。Microsoftもこれらを修正の代替ではなく一時的な措置と位置付けています。

### NemesIIS: legacy path handlingを無効化（.NET 4.xアプリ）

アプリケーションプールがCLR v4.0のすべてのASP.NETアプリ（各サイトのルートアプリを含む）で実施します。方法は2つです。

方法A（推奨）: 各アプリの `web.config` にスイッチを明示します。インストール済み.NET Frameworkが4.6.2以上であることが前提です（2008 R2では最大4.8まで導入可能）。

```xml
<configuration>
  <runtime>
    <AppContextSwitchOverrides value="Switch.System.IO.UseLegacyPathHandling=false" />
  </runtime>
</configuration>
```

すでに `true` に設定されている場所（`web.config`、`machine.config`、レジストリ、起動コード）があれば、すべて `false` に変更します。

方法B: `<httpRuntime targetFramework>` を4.6.2以上に上げます。`<compilation>` 側の `targetFramework` では効果がありません。この値は他のASP.NET動作も変えるため、必ずテストしてから適用してください。

```xml
<system.web>
  <httpRuntime targetFramework="4.8" />
</system.web>
```

あわせて、`urlLinePragmas="true"` が設定されている箇所（`web.config` の `<compilation>`、`.aspx` 等のディレクティブ）があれば `false` に変更します。既定値は `false` です。

**CLR v2.0（.NET 2.0〜3.5）のアプリでは legacy path handlingを無効化できません。** その場合は後述のRequest Filtering、アクセス制限、WAFが主な防御になります。

### IIS Request Filtering（IIS 7.5以降に内蔵）

管理者コマンドプロンプトで、サーバー全体に適用する例です。適用前に `applicationHost.config` をバックアップしてください。

```bat
%windir%\system32\inetsrv\appcmd set config /section:system.webServer/security/requestFiltering /allowDoubleEscaping:false
%windir%\system32\inetsrv\appcmd set config /section:system.webServer/security/requestFiltering /+denyUrlSequences.[sequence='...']
%windir%\system32\inetsrv\appcmd set config /section:system.webServer/security/requestFiltering /+denyUrlSequences.[sequence='aspnet_webadmin']
%windir%\system32\inetsrv\appcmd set config /section:system.webServer/security/requestFiltering /+denyUrlSequences.[sequence='WinSxS']
```

テストのうえで検討する項目です。

- `allowHighBitCharacters:false` ― URLに非ASCII文字（日本語ファイル名など）が一切ないサイトのみ。NemesIISが使うUnicode引用符などの遮断を狙います。
- `requestLimits.maxUrl` / `maxQueryString` の縮小 ― 攻撃は259文字を超える長いパスを使うため、通常URLが短いサイトでは効果があります。ログで通常の最大長を確認してから決めてください。
- クッキーレスセッションを使わないサイトでは、URLシーケンス `(X(` の拒否も検討できます。ただし変形があるため完全な遮断ではありません。

### CVE-2026-105519について

サーバー設定による回避策はMicrosoftから提示されていません。暫定措置はアクセス制限とWAFです。`web.config` に固定machineKeyがある場合、自動生成キーへの変更でコード実行への連鎖は断てますが（Webファームではノード間のキー共有と、既存クッキー・ViewStateの無効化に注意）、認証回避自体は残ります。

### 共通の堅牢化

- 使っていないサイト（Default Web Siteなど）・ハンドラー・モジュールの削除
- ASP.NETを使っていないサーバーではASP.NETハンドラーを削除し、プールを「マネージコードなし」にする（NemesIISの経路が消えます）
- アプリケーションプールアカウントの最小権限、Webルートの読み取り専用化
- 接続元IP制限、またはVPN配下への配置。アウトバウンド通信の制限も侵害時の被害拡大を抑えます

## 3. バージョン別の完全対応とWAF対応

### Windows Server 2008 R2（IIS 7.5）

- 対象: NemesIIS、CVE-2026-105519。IIS2BleedはHTTP/2非対応のため対象外
- 暫定対応: CLR v4.0プールならlegacy path handling無効化（.NET 4.6.2以上が必要、最大4.8）。Request Filtering、アクセス制限
- 完全対応: **Microsoftの修正プログラムはありません**（サポート終了済み）。完全対応はサポート中のWindows Serverへの移行です。移行までの橋渡しとして、サードパーティのマイクロパッチ（0patchが2008 R2向けに両CVE分を提供）も選択肢になりますが、公式修正ではないため、顧客承認と動作テストが前提です
- WAF対応: 後述の共通WAF対応を実施。特にオリジンへの直接接続遮断が重要です

### Windows Server 2012 / 2012 R2（IIS 8.0 / 8.5）

- 対象: NemesIIS、CVE-2026-105519。IIS2Bleedは対象外
- 暫定対応: 2008 R2と同様（.NET 4.8まで導入可能）
- 完全対応: こちらも**Microsoftの修正プログラムはありません**。移行が完全対応です。マイクロパッチの提供もあります
- WAF対応: 共通WAF対応を実施

### Windows Server 2016（IIS 10.0）

- 対象: NemesIIS、CVE-2026-105519。IIS2BleedはMicrosoftの対象一覧に含まれていません
- 暫定対応: legacy path handling無効化、Request Filtering、アクセス制限
- 完全対応: .NET Framework更新 **KB5137295**（.NET 4.8）または **KB5134786**（3.5 / 4.6.2〜4.7.2）と、Windows緊急更新 **KB5143581** の両方を適用し、サーバーを再起動
- WAF対応: 共通WAF対応を実施（パッチ適用までの間）

### Windows Server 2019（IIS 10.0）

- 対象: 3件すべて
- 暫定対応: legacy path handling無効化、Request Filtering。IIS2Bleedについては、WAF／プロキシからオリジンへの通信をHTTP/1.1にすることで脆弱なコード経路を避けられます
- 完全対応: .NET Framework更新 **KB5137289**（.NET 4.8）または **KB5137290**（4.6.2〜4.7.2）と、Windows緊急更新 **KB5143582** の両方を適用し、サーバーを再起動
- WAF対応: 共通WAF対応を実施

### Windows Server 2022（IIS 10.0）

- 対象: 3件すべて
- 暫定対応: 2019と同様
- 完全対応: .NET Framework更新 **KB5137284**（.NET 4.8.1）または **KB5137287**（.NET 4.8）と、Windows緊急更新 **KB5143584** の両方を適用し、サーバーを再起動
- WAF対応: 共通WAF対応を実施

### Windows Server 2025（IIS 10.0）

- 対象: 3件すべて
- 暫定対応: 2019と同様
- 完全対応: .NET Framework更新 **KB5137282** と、Windows緊急更新 **KB5143580** の両方を適用し、サーバーを再起動
- WAF対応: 共通WAF対応を実施

## 4. WAFによる対応（共通）

WAFは有効な暫定防御ですが、修正プログラムの代替にはなりません。次の条件を満たして初めて防御として成立します。

1. ルールが検知・ログモードではなく**遮断モード**であること
2. WAFを経由しないオリジン80/443への直接接続が遮断されていること（オリジンIP、代替ホスト名、IPv6経由の迂回を含む）
3. WAFが正規化前の元のURIを検査すること
4. 内部ネットワークのIIS間伝播は境界WAFでは止められないこと（内部サーバーも点検・修正が必要）

ベンダー別の状況です。

- **Azure WAF**: NemesIIS向けにカスタムルール（`CVE2026142748` 等）が公開されています。CVE-2026-105519については、Front Door DRS 2.0〜2.2でマネージドルール **99001023**（既定で無効のため明示的に有効化）と **930100 / 930110** の有効化、Application Gatewayではカスタムルール `CVE2026105519` の適用が案内されています。ポリシーがPreventionモードであることも確認してください。
- **Cloudflare**: FreeおよびManaged Rulesetに3件すべての遮断ルールが配信済みです。ルールセットが有効で、例外（スキップ）ルールで無効化されていないか確認してください。
- **AWS WAF**: マネージドルールグループの更新で検知が追加されています。既定がCountの場合はBlockへの上書きを検討してください。
- **自前WAF／ModSecurity等**: クッキーレストークン `(X(`、Unicode引用符（U+201C / U+201D）や行区切り（U+2028 / U+2029）、`/..?` や `%2e%2e` のようなトラバーサル、異常に長いURLパス、`WebResource.axd` とトラバーサルの組み合わせ、`.config` ファイルへの要求などを遮断対象としてください。正常なクッキーレス利用や日本語URLがあるサイトでは誤検知に注意が必要です。
- **IIS2Bleed**: WAF／プロキシからオリジンIISへの通信をHTTP/1.1にすれば、脆弱なHTTP/2・HTTP/3処理経路自体を避けられます。HTTP/2をオリジンまで透過させる構成では、シグネチャ検知に依存することになります。

## 修正後の確認と侵害調査

2026年12月8日以降にインターネットへ公開されていたサーバーは、修正後も侵害痕跡の確認が必要です。修正プログラムは新たな攻撃を止めるだけで、すでに設置されたWebシェルや漏えいしたmachineKeyを無効化しません。

- 点検スクリプトの詳細セクションで、新規 `.aspx`、見覚えのないタスク、`w3wp.exe` の子プロセスを確認
- IISログでクッキーレストークンやトラバーサルを含む要求を確認
- 侵害を否定できない場合は、machineKey、`web.config` 内のDBパスワード、アプリの秘密情報を交換

## まとめ

- まず点検スクリプトで対象かどうかを確定させる（`[VERDICT]` を読む）
- Server 2016以降は、.NET更新とWindows緊急更新の**両方**を適用して再起動するのが完全対応
- Server 2008 R2 / 2012 / 2012 R2は修正プログラムがないため、設定による暫定対応とWAFで守りながら、移行計画を立てることが完全対応
- WAFは遮断モード＋オリジン直接接続遮断が前提。パッチの代替にはならない

## 参考情報

- Microsoft Security Blog: [Critical ASP.NET and IIS vulnerabilities: Exploitation, mitigation, and Microsoft guidance](https://www.microsoft.com/en-us/security/blog/2026/12/11/critical-asp-net-iis-vulnerabilities-exploitation-mitigation-Microsoft-defender-guidance/){:target="_blank"}
- Cloudflare WAF Changelog: [https://developers.cloudflare.com/changelog/product/waf/](https://developers.cloudflare.com/changelog/product/waf/){:target="_blank"}
- 0patch サポート: [Patches for CVE-2026-142748 (NemesIIS) and CVE-2026-105519](https://support.0patch.com/hc/en-us/articles/41809773803282-Patches-for-CVE-2026-142748-NemesIIS-and-CVE-2026-105519){:target="_blank"}

サーバーの移行やWAF導入、脆弱性対応でお困りの場合は、[東洋インターネットサービス株式会社](https://www.tyis.co.jp/)までお気軽にご相談ください。
