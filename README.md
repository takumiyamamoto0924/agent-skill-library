# agent-skill-library

エージェント非依存のAIスキルライブラリ。Claude、Codex、その他のAIエージェントで共通利用できるスキルを管理します。

## ディレクトリ構成

```
skills/
├── git/          Git操作・ブランチ管理・PR・コードレビュー関連
├── coding/       コード生成・リファクタ・テスト・デバッグ関連
├── devops/       CI/CD・デプロイ・インフラ関連
├── research/     調査・情報収集・要約関連
├── writing/      ドキュメント・コメント・仕様書作成関連
├── meta/         エージェント自身の動作制御・メモリ管理関連
└── integration/  外部ツール・サービス連携関連
```

## スキルの書き方

[docs/how-to-write-skill.md](docs/how-to-write-skill.md) を参照。

## 使い方

各スキルの `.md` ファイルをエージェントのプロンプトに読み込むか、ツールのスキル設定に登録して使用します。
