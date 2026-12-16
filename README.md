# 社会学系4学会誌における二次分析の利用実態（SSJDA 二次分析実態調査2026）

東京大学社会科学研究所 附属社会調査・データアーカイブ研究センター（CSRDA）が実施した、
日本の社会学系学会誌に掲載された実証研究のうち、既存データの二次分析が占める割合の調査です。
CSRDA創立30周年記念シンポジウム（2026年12月15日）での報告スライドと、集計に使ったデータとコードを公開しています。
スライドは [こちら](https://ssjda-lab.github.io/csrda30-symposium-secondary-analysis/presentation.html) から閲覧できます。

## ファイル構成

```
presentation.qmd           報告スライド（Quarto revealjs）
presentation.html          報告スライド（HTML）
slides.css                 報告スライド用CSS
slides-fit.html            報告スライドの余白の自動調整（本文の文字の大きさと行間を各スライドに合わせる）
assets/donation_qr.svg     寄付ページ（東京大学基金）へのQRコード
R/functions.R              集計・作図の関数
data/journals.csv          対象誌の一覧（略号・誌名・ファイル名など）
data/articles/             二次分析実態調査データ（誌ごとに1ファイル）
  shakaigaku_hyoron.csv          社会学評論
  riron_to_hoho.csv              理論と方法
  kyoiku_shakaigaku_kenkyu.csv   教育社会学研究
  kazoku_shakaigaku_kenkyu.csv   家族社会学研究
data/ssjda_stats.csv       SSJDAの寄託・利用統計（報告スライド内で使用）
csrda30-symposium-secondary-analysis.Rproj  RStudio のプロジェクトファイル
LICENSE                    コードのライセンス（MIT License）
LICENSE-DATA               データ・スライドのライセンス（CC BY 4.0）
```

## 再現手順

```sh
# 必要パッケージ
Rscript -e 'install.packages(c("dplyr","tidyr","readr","ggplot2","scales","knitr","rmarkdown","ragg","systemfonts"))'

# スライド生成
quarto render presentation.qmd
```

CSVはいずれも UTF-8（BOMなし）です。Excel で開くと文字化けする場合は、「データ」→「テキストまたはCSVから」で UTF-8 を指定して読み込んでください。

## 調査の対象と方法
### 対象

| 学会誌 | 学会 |
|---|---|
| 社会学評論 | 日本社会学会 |
| 理論と方法 | 数理社会学会 |
| 教育社会学研究 | 日本教育社会学会 | 
| 家族社会学研究 | 日本家族社会学会 | 

### 方法

1. **論文の抽出：** J-STAGE の検索（調査 OR 統計 OR アンケート）で4誌の論文を検索し、実証研究の候補としました。外部に委託した抽出・分類作業の結果も照合用のデータとして用い、J-STAGE の掲載情報と突き合わせて、漏れと重複を確認しました。
2. **データの種類の分類：** J-STAGE の要旨（判断できない場合は本文PDF）をもとに、照合用データの備考も参考にして、Claude（AI）が各論文を下記の A〜D に分類しました。AI が判断しきれなかった190本は、SSJDAの担当者が目視で確認して分類を確定しました（`checked_by_staff`）。
3. **分析対象の確定：** 分類の際、候補のうちデータの分析を含まないと判断した14本（方法の解説、数理モデル・シミュレーション、研究動向のレビューなど）は分析対象から除きました。`data/articles/` のCSVには、この14本を除いた分析対象の論文だけを収録しています。
4. **書誌情報：** 各論文の J-STAGE 論文ページ（日本語表示）から取得しました（2026年12月）。

## データ項目（data/journals.csv）

対象誌の一覧です。`data/articles/` のファイルはこの表にもとづいて読み込みます（`R/functions.R` の `load_articles()`）。

| 列 | 内容 |
|---|---|
| code | 誌の略号（論文IDの頭に付く） |
| journal / journal_en | 誌名・英文誌名 |
| file | `data/articles/` のファイル名（日本語誌名のローマ字） |
| publisher | 発行学会 |
| jstage_codes | J-STAGE の誌コード（時期によって変わる誌は複数。「; 」区切り） |

対象誌を追加するときは、この表に1行足し、同じ列構成のCSVを `data/articles/` に置きます。読み込み時に、ファイルの有無、列のそろい、論文IDの重複を自動で確認します。

## データ項目（data/articles/*.csv）

すべてのファイルが同じ列構成です。R では `load_articles()`（`R/functions.R`）で、全誌を1つのデータにまとめて読み込めます。

| 列 | 内容 |
|---|---|
| id | 論文ID（誌の略号＋誌ごとの通し番号。略号は `data/journals.csv` の `code`） |
| journal | 学会誌名 |
| year | 発行年（J-STAGE の書誌表示「YYYY 年 NN 巻 …」の年） |
| volume / issue / pages | 巻・号・ページ（号のない誌は空欄） |
| title / subtitle | 論文タイトル・副題（J-STAGE の表示のまま） |
| authors / affiliations | 著者・所属（J-STAGE の表示順。複数は「; 」区切り） |
| doi / url | DOI、J-STAGE 論文ページのURL |
| cat_A | A 自ら収集したデータ（調査・インタビュー・フィールドワーク・実験など。執筆者が関係する調査を含む） |
| cat_B | B 公開・提供された調査・統計データの二次利用（背景としての数値の引用は含めない） |
| cat_B1〜cat_B4 | B の内訳：B1 アーカイブ等の調査個票（SSM・NFRJ・JGSS 等を含む）／B2 政府統計の公表集計（OECD・UNDP等の国際機関を含む）／B3 政府統計の個票／B4 その他の提供データ（民間・自治体など） |
| cat_C | C 資料・記録（新聞・雑誌、公文書、史料、名簿など） |
| cat_D | D 公開質的データの再利用 |
| datasets | 使用データ名（判明したもの） |
| checked_by_staff | 担当者が目視で確認して分類を確定した論文（TRUE）。FALSE は AI の判定をそのまま用いた論文 |

A〜D は1本の論文で複数に当てはまることがあります。アブストラクトとキーワードは、J-STAGE掲載テキストの再配布を避けるため公開データに含めていません。各論文のURLから参照できます。

## データ項目（data/ssjda_stats.csv）

SSJDAホームページで公表している [寄託・利用統計](https://csrda.iss.u-tokyo.ac.jp/infrastructure/ssjda/stat/) のデータです。報告スライドの中では `cumulative_datasets` と `applicant_researchers` を使用しています。

| 列 | 内容 |
|---|---|
| year | 年度（西暦） |
| new_datasets | 新規公開データセット数 |
| cumulative_datasets | 累積公開データセット数 |
| applicant_researchers | 利用申請研究者数 |
| applications | 利用申請件数 |
| datasets_provided | 提供データセット数 |
| publications | 二次分析成果（論文・著書等）件数 |
| db_searches | 収録調査データベース検索件数（2002年度以降。それ以前は空欄。2008年度の減少は、この年度に公開データリストのページを設けたため） |
| list_access | 公開データリストアクセス件数（2008年度以降。それ以前は空欄） |

## 注意

- 二次分析の普及度を測る指標の分母は「J-STAGE 検索（調査 OR 統計 OR アンケート）で抽出した候補のうち、データの分析を含む実証研究論文」であり、各誌の全掲載論文ではありません。
- 集計対象は4誌で年次がそろう1998–2024年です。CSVには2025・2026年の論文も含まれており、集計時に `R/functions.R` の `YEAR_MIN`・`YEAR_MAX` で絞り込んでいます。
- 時系列比較をする際、論文数は「区分内の論文数 ÷ 区分の年数」の1年あたりの値（論文刊行**率**）に基づいて比較しています。

## ライセンス

| 対象 | ライセンス |
|---|---|
| コード（`R/`、`presentation.qmd`、`slides.css`、`slides-fit.html`） | [MIT License](LICENSE) |
| データ（`data/` のCSV）・スライド（`presentation.html`） | [クリエイティブ・コモンズ 表示 4.0 国際（CC BY 4.0）](LICENSE-DATA)（[日本語の概要](https://creativecommons.org/licenses/by/4.0/deed.ja)） |

- `data/articles/` のCSVのうち、書誌情報（`year` から `url` まで）は J-STAGE に掲載された情報です。CC BY 4.0 の対象は、SSJDA が作成した部分（論文の選定、A〜D の分類、使用データ名、整形）です。
- `data/ssjda_stats.csv` は SSJDA ホームページの公表値です。

### 出典の表示例

> 東京大学社会科学研究所附属社会調査・データアーカイブ研究センター（2026）「社会学系4学会誌における二次分析の利用実態（SSJDA 二次分析実態調査2026）」https://github.com/ssjda-lab/csrda30-symposium-secondary-analysis
