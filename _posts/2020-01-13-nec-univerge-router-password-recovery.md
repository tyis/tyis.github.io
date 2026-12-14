---
title: "NEC UNIVERGEルータのパスワードを忘れた場合"
date: 2020-01-13 16:00:00 +0900
last_modified_at: 2026-12-15 02:30:00 +0900
categories: [ネットワーク, NEC]
tags: [NEC, UNIVERGE, IX, ルーター, パスワードリカバリー, スーパーリセット]
description: "NEC UNIVERGE IXルーターの管理者パスワードを忘れた場合のスーパーリセット手順です。実行すると設定が工場出荷時へ戻るため、事前にコンフィグ保存可否とローカルコンソール接続を確認してください。"
excerpt: "NEC UNIVERGE IXルーターの管理者パスワードを忘れた場合に、ブートモニタからスーパーリセットして工場出荷時の設定へ戻す手順をまとめます。"
permalink: /nec-univerge-router-password-recovery/
published: true
comments: true
---

![NEC UNIVERGE Super Reset Process]({{ site.url }}/assets/images/posts/2020-01-13/nec-router-reset.svg)

#### NECではパスワードリカバリーをスーパリセットと言うらしく、下記の様にパスワードをリセットする事が可能です。
#### 注意事項ですが、すべての設定が消えてしまうので注意してください。

### スーパーリセット
アドミニストレータ権限ユーザのパスワードを忘れてしまったときや、すべての設定データを工場出荷時の設定に戻したいときには、スーパーリセットを行います 。
* 注意　スーパーリセットを行うと、工場出荷時の設定となるため、ローカルコンソールのみからのアクセスとなります。
* 注意　スーパーリセットを行うと、ランニングコンフィグ、スタートアップコンフィグの設定情報もすべて消去されます。ただし、ライセンスキーは消去されません。
* メモ　現在のランニングコンフィグの設定内容を保存しておきたい場合には、本章「コンフィグの管理」を参照して、スーパーリセット前に保存してください。
* メモ　スーパーリセットを行っても、日付・時刻の値は保持されます。 

#### **スーパーリセット手順**
1\. **電源スイッチONによる起動**

本製品にローカルコンソールを接続した状態で、電源スイッチをONにします。

2\. **ブートモニタモードへの移行**

プログラムファイルのロード中を示す文字「##」が出力されている途中でCtrl+cを入力し、ブートモニタモードに移行します。
```
NEC Bootstrap SoftwareCopyright
© NEC Corporation 2001-2014. All rights reserved.

%BOOT-INFO: Trying flash load, exec-image [ix2215-ms-9.0.9.ldc].
Loading: #########　　　＜－－－Ctrl+Cを入力
NEC Bootstrap Software, Version 6.0
Copyright © NEC Corporation 2001-2014. All rights reserved.
boot[0]>  
```
3\. **スーパーリセット実行**

ccコマンドを実行し、スタートアップコンフィグを削除します。
```
boot[0]> cc　＜－－Enter
Enter “Y” to clear startup configuration: y
% Startup configuration is cleared.

NEC Bootstrap Software, Version 6.0
Copyright © NEC Corporation 2001-2014. All rights reserved.
boot[0]>
```
4\. **プログラムファイルの起動**

bコマンドを実行し、プログラムファイルのロードを開始します 。
```
boot[0]>b 　　＜－－Enter
NEC Bootstrap Software
Copyright © NEC Corporation 2001-2014. All rights reserved.

%BOOT-INFO: Trying flash load, exec-image [ix2215-ms-9.0.9.ldc].
Loading: ##################################### [OK]

<省略>

Router# 
```
## 初期化完了！

## 初期化後の再設定・代替機の相談

スーパーリセット後は工場出荷時の設定に戻るため、WAN/LAN、VPN、ルーティング、フィルタなどの再設定が必要です。拠点間VPNを再構築する場合は、[NEC UNIVERGE IXで構築するSite-to-Site IPsec VPN構築ガイド](https://shop.tyis.co.jp/nec-ix-site-to-site-vpn-guide/)と[VPNルーター比較](https://shop.tyis.co.jp/vpn-router-comparison/)も参考にしてください。機種固有の初期化例として、[NEC IX2105Z 初期化](https://blog.tyis.co.jp/nec-ix2105z-factory-reset/)も公開しています。

代替機や検証機が必要な場合は、東洋電子商会のNEC中古機器も確認できます。以下は**2026年12月15日確認時点で在庫あり**だった商品です。在庫と価格は変動するため、購入前に商品ページで最新状態を確認してください。

- [NEC UNIVERGE IX2105 ルーター](https://shop.tyis.co.jp/products/NEC-IX2105/) ― 5,000円
- [NEC UNIVERGE IX2106 ルーター](https://shop.tyis.co.jp/products/NEC-IX2106/) ― 10,000円
- [NEC UNIVERGE IX2215 ルーター](https://shop.tyis.co.jp/products/NEC-IX2215/) ― 20,000円
- [NEC中古ネットワーク機器一覧](https://shop.tyis.co.jp/nec/)
- [中古ネットワーク機器の保守サービス](https://shop.tyis.co.jp/maintenance/) ― 先出しセンドバック・オンサイト対応