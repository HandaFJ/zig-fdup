# fdup (重複ファイル検出ツール)

指定したディレクトリ内の重複ファイルを検出するシンプルな CLI ツールです。

## 必要環境

- Zig **0.17.1**

## ディレクトリ構成

```text
.
├── README.md          # プロジェクトの説明・使い方
├── build.zig          # ビルド設定（実行ファイル・テスト定義）
├── build.zig.zon      # パッケージ情報・メタデータ
├── sample             # 動作確認用のサンプルファイル群
│   ├── dup_1.txt      # 重複テスト用ファイル 1
│   ├── dup_2.txt      # 重複テスト用ファイル 2（dup_1.txt と同一内容）
│   └── sample.txt     # 重複なしの確認用ファイル
├── src
│   ├── main.zig       # CLI エントリポイント（引数処理・結果表示）
│   └── root.zig       # コアロジック（走査・ハッシュ比較・テスト）
└── zig-out
    └── bin
        └── fdup       # ビルドされた実行バイナリ（通常は .gitignore 対象）
```

## ビルドと実行

```sh
git clone {このリポジトリ}
cd fdup
zig build -Doptimize=ReleaseSafe
```

ビルドしたバイナリは zig-out/bin/fdup に出力されます。

## 実行結果例

`./sample` 内に重複ファイル（`dup_1.txt` と `dup_2.txt`）がある場合の出力例です。

```text
% ./zig-out/bin/fdup ./sample

[Group 1] Size: 21 bytes | SHA-256: 0123456789abcdef
  - ./sample/dup_1.txt
  - ./sample/dup_2.txt
```

重複が見つからない場合は次のように表示されます。

```text
% ./zig-out/bin/fdup ./src
No duplicate files found in './src'.
```

## 使い方

```Bash
# カレントディレクトリを確認
./zig-out/bin/fdup .

# 指定ディレクトリを確認
./zig-out/bin/fdup ~/Downloads
```

## テストの実行

```Bash
zig build test
```
