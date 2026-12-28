# docker-edcb

## 概要

[EDCB](https://github.com/xtne6f/EDCB)（Electronic Program Guide Data Capture）の Docker イメージです。日本のテレビ録画および EPG 管理システムをコンテナで実行するためのものです。

以下のコンポーネントをまとめたイメージです：

- **[EDCB](https://github.com/xtne6f/EDCB)** - EPG 取得・録画ソフトウェア
- **[EDCB Material WebUI](https://github.com/EMWUI/EDCB_Material_WebUI)** - EDCB 向けモダン Web UI
- **[BonDriver_LinuxMirakc](https://github.com/msageha/BonDriver_LinuxMirakc)** - [Mirakc](https://github.com/mirakc/mirakc) 連携用 Linux チューナードライバー

## イメージ

GHCR で `linux/amd64` と `linux/arm64` 向けに公開しています。

```sh
docker pull ghcr.io/longkey1/edcb:latest
```

## 使い方

コンテナ起動時に `entrypoint.sh` が `EpgDataCap_Bon` でチャンネルスキャンを実行します。

```sh
sleep 15
/usr/local/bin/EpgDataCap_Bon -d BonDriver_LinuxMirakc.so -chscan
```

データは `/var/local/edcb` 以下に保存されます。

## Intel Quick Sync Video（QSV）

amd64 版には Debian non-free を有効にして `intel-media-va-driver-non-free` と `libmfx-gen1.2` を同梱しています。arm64 版にはこの2パッケージを含めません。EDCB が使う `pkill`（procps）は両方に含まれます。

対応する Intel GPU を使う場合は、ホストで `ls -l /dev/dri/renderD*` を確認し、Compose の EDCB サービスに対象デバイスを追加します。

```yaml
services:
  edcb:
    devices:
      - /dev/dri/renderD128:/dev/dri/renderD128
```

非 root で実行する場合は、必要に応じて `stat -c %g /dev/dri/renderD128` で調べたグループ ID をサービスの `group_add` に指定してください。QSV を使うには、配信側でも対応する FFmpeg エンコーダー（例 `h264_qsv`）を指定します。

## E3 に JavaScript と CSS を追加する

E3 の画面をカスタマイズするには、ホストの `./custom/` に `custom.js` または `custom.css` を置きます。**信頼できる JavaScript だけを配置してください。** 閲覧者のブラウザーで E3 本体と同じ権限で動作し、録画予約などの API にアクセスできます。

Compose ファイルと同じ場所に `mkdir -p custom` でディレクトリを作り、既存の EDCB サービスの `volumes` に次のマウントを追加します。ディレクトリ単位で読み取り専用にすると、ホスト側でファイルを差し替えた場合も反映できます。

```yaml
services:
  edcb:
    volumes:
      - ./custom:/var/local/edcb/HttpPublic/E3/custom:ro
```

マウントを追加したら `docker compose up -d edcb` で反映します。以降は E3 のページを再読み込みするだけで変更を確認できます。

- E3 の Lua がリクエストごとに両ファイルを個別に確認し、読み取れるものだけを HTML に追加します。片方だけでも利用でき、両方なければ標準の画面になります。空ファイルは不要で、存在しないファイルへのリクエストも発生しません。
- `custom.css` は標準スタイルの後に読み込まれます。`custom.js` は `defer` 付きで Alpine.js 本体より先に実行されるため、次のように初期化イベントを購読できます。

```js
document.addEventListener('alpine:init', () => {
  console.log('E3 extension loaded')
})
```

- 各 URL の `?v=` にはファイル内容のハッシュが付きます。内容を変更したファイルだけ URL が変わり、ブラウザーの古いキャッシュを避けられます。
- 無効化するには対象ファイルを削除または改名し、ページを再読み込みします。両方を外す場合はマウント設定を削除してコンテナを再作成する方法もあります。

## タグと更新

- `latest` は最新の公開イメージです。
- `<EDCBのリリース名>-latest` はその EDCB 版向けの最新イメージです。
- `work-plus-s-261128-webui-07e46c8` のようなタグで、EDCB と WebUI の組み合わせを指定できます。

週に1回程度、EDCB の安定版 `work-plus-s-YYMMDD` を確認します。`work-plus-s-260904` 以降で未公開の EDCB リリースを補完し、最新の EDCB リリースは実行時点の EMWUI の既定ブランチ先端と組み合わせます。EMWUI のコミットは実行ごとに一度取得し、ビルドには完全な SHA を渡します。Actions タブから手動でも実行できます。

補完が済むと、EDCB と WebUI の版に変更がない場合も最新のベースイメージと Debian パッケージで再ビルドし、`latest` と現行版の `-latest` を更新します。公開済みの組み合わせタグは保持します。手動で GitHub Release を作る場合は、引き続き `.edcb-release` と `.emwui-commit` の組み合わせを使います。BonDriver_LinuxMirakc は週次公開・手動リリースともに Dockerfile の `BONDRIVER_COMMIT`（`8d74b60`）に固定しています。

現在の版は[公開タグ](https://github.com/users/longkey1/packages/container/package/edcb)、更新結果は[実行履歴](https://github.com/longkey1/docker-edcb/actions/workflows/build_and_push_image.yml)で確認できます。


## BonDriver のバリアント

分割 BonDriver 用のシンボリックリンクが含まれています：

| ファイル | 説明 |
|----------|------|
| `BonDriver_LinuxMirakc.so` | 全チャンネル（地上波＋衛星） |
| `BonDriver_LinuxMirakc_T.so` | 地上波のみ |
| `BonDriver_LinuxMirakc_S.so` | 衛星（BS/CS）のみ |

各 `.so` に対応する `.ini` 設定ファイルも含まれます。

## 手動リリース

手動リリースに使う EDCB のタグは [`.edcb-release`](.edcb-release) にあります。

リリースを更新する場合はこのファイルを書き換えてください。手動の GitHub Release とローカルビルドで参照されます。

EMWUI のコミットは `.emwui-commit` に40桁のハッシュで固定しています。更新する場合は、使用するコミットのハッシュに書き換えてください。最新のコミットは次のコマンドで確認できます：

```sh
git ls-remote https://github.com/EMWUI/EDCB_Material_WebUI.git HEAD
```

リリースタグは `<EDCBのリリース名>-webui-<EMWUIのコミットハッシュ先頭7桁>` です（例：`work-plus-s-260904-webui-aa938f0`）。同じ組み合わせでは同じタグになります。

設定ファイルの変更をコミットしてから、次のコマンドでリリースします：

```sh
make release              # タグを確認（dry run）
make release dryrun=false # タグをプッシュして GitHub Release を作成
```

同じバージョンのイメージを作り直す場合は `make re-release tag=work-plus-s-260904-webui-aa938f0 dryrun=false` を使用します。タグは現在の設定ファイルの組み合わせと一致する必要があります。既存の `-webui-` が入っていないタグも再リリースできます。

Debian のメジャー更新は Dependabot が PR を作り、amd64・arm64 のビルドと動作確認が成功するとマージされます。

## ローカルビルド

Debian のベースイメージは `Dockerfile` で指定します。

```sh
docker build \
  --build-arg EDCB_RELEASE=$(cat .edcb-release) \
  --build-arg EMWUI_COMMIT=$(cat .emwui-commit) \
  -t edcb .
```
