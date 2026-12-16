# ============================================================================= #
# functions.R  — 集計とグラフ作成の共通関数（presentation.qmd から source される）
# ============================================================================= #

suppressPackageStartupMessages({
  library(dplyr)
  library(tidyr)
  library(readr)
  library(ggplot2)
  library(scales)
})

ARTICLES_DIR  <- "data/articles"       # 公開用データ（誌ごとに1ファイル、1論文1行。書誌情報と A〜D の分類）
JOURNALS_PATH <- "data/journals.csv"   # 対象誌の一覧（略号・誌名・ファイル名など）。誌を追加するときはここに1行足す
JOURNAL_LIST  <- read_csv(JOURNALS_PATH, show_col_types = FALSE, col_types = cols(.default = "c"))
JOURNALS      <- JOURNAL_LIST$journal  # 図表での誌の並び順もこの表の順
POOLED    <- "4誌計"

# 学会名（レポート本文で使う）
SOCIETY <- c(
  "社会学評論"     = "日本社会学会",
  "理論と方法"     = "数理社会学会",
  "教育社会学研究" = "日本教育社会学会",
  "家族社会学研究" = "日本家族社会学会"
)

# 配色: 4誌はカテゴリ色を固定順で、4誌計は濃いグレー（色覚多様性チェック済み）
JOURNAL_COLORS <- c(
  "社会学評論"     = "#2a78d6",
  "理論と方法"     = "#eb6834",
  "教育社会学研究" = "#1baf7a",
  "家族社会学研究" = "#eda100",
  "4誌計"          = "#3a3a38"
)
JOURNAL_SHAPES <- c("社会学評論" = 16, "理論と方法" = 17, "教育社会学研究" = 15,
                    "家族社会学研究" = 18, "4誌計" = 21)
INK   <- "#22262b"
MUTED <- "#667085"

# 日本語フォント: 実行環境にあるものを優先順に選ぶ（Mac / Linux / Windows）
pick_cjk_font <- function() {
  cands <- c("Hiragino Sans", "Hiragino Kaku Gothic ProN", "Noto Sans CJK JP",
             "Noto Sans JP", "Yu Gothic", "Meiryo")
  if (requireNamespace("systemfonts", quietly = TRUE)) {
    have <- unique(systemfonts::system_fonts()$family)
    hit  <- cands[cands %in% have]
    if (length(hit)) return(hit[1])
  }
  "sans"
}
CJK_FONT <- pick_cjk_font()

# --- 集計対象の年次 -------------------------------------------------------------
# 4誌すべてで収録がそろう 1998–2024年を集計対象とする。
# （data/articles.csv には2025・2026年の論文も含まれる。集計時にここで絞り込む）
YEAR_MIN <- 1998L
YEAR_MAX <- 2024L

# --- 4年区切りの時期 ----------------------------------------------------------
# 1998年から4年ごとに区切る。27年間なので最後の区分（2022–2024）は3年間になる。
PERIOD_BREAKS <- c(seq(YEAR_MIN, YEAR_MAX, by = 4L), YEAR_MAX + 1L)
PERIOD_LABELS <- vapply(seq_len(length(PERIOD_BREAKS) - 1), function(k) {
  paste0(PERIOD_BREAKS[k], "–", PERIOD_BREAKS[k + 1] - 1L)
}, character(1))
PERIOD_YEARS  <- setNames(diff(PERIOD_BREAKS), PERIOD_LABELS)   # 各区分の年数
to_period <- function(year) {
  factor(cut(year, breaks = PERIOD_BREAKS, labels = PERIOD_LABELS, right = FALSE),
         levels = PERIOD_LABELS)
}

# --- データの種類（SSJDAによる A〜D の分類） -----------------------------------------
CAT_LABELS <- c(cat_A = "A 自ら収集", cat_B = "B 公開データの二次利用",
                cat_C = "C 資料・記録", cat_D = "D 公開質的データ")
B_LABELS   <- c(cat_B1 = "B1 アーカイブ等の調査個票", cat_B2 = "B2 政府統計の公表集計",
                cat_B3 = "B3 政府統計の個票", cat_B4 = "B4 その他の提供データ")
# 排他的な類型（図の積み上げ用）：Bを含むか → Aを含むか → C・Dのみ
#   「自ら収集したデータのみ（A）」は、公開データ（B）を使わない論文で、資料・記録（C）との併用を含む。
TYPE_LEVELS <- c("公開データを利用（B）", "自ら収集したデータのみ（A）", "資料・記録のみ（C・D）")
TYPE_COLORS <- setNames(c("#1c5cab", "#c9cfd8", "#e2b97f"), TYPE_LEVELS)

# data/articles/ の誌ごとのCSVを data/journals.csv に従って読み込み、1つにまとめる
# （収録しているのは分析対象の実証研究のみ）
ARTICLE_COLS <- cols(.default = col_character(), year = col_integer(),
                     checked_by_staff = col_logical(),
                     cat_A = col_logical(), cat_B = col_logical(),
                     cat_C = col_logical(), cat_D = col_logical(),
                     cat_B1 = col_logical(), cat_B2 = col_logical(),
                     cat_B3 = col_logical(), cat_B4 = col_logical())

read_article_files <- function(dir = ARTICLES_DIR, journals = JOURNAL_LIST) {
  files <- file.path(dir, journals$file)
  missing <- files[!file.exists(files)]
  if (length(missing)) stop("data/journals.csv にある誌のファイルが見つかりません: ", paste(missing, collapse = ", "))
  extra <- setdiff(list.files(dir, pattern = "\\.csv$"), journals$file)
  if (length(extra)) warning("data/journals.csv にないファイルは読み込みません: ", paste(extra, collapse = ", "))
  parts <- lapply(files, read_csv, show_col_types = FALSE, col_types = ARTICLE_COLS)
  ref <- names(parts[[1]])
  for (k in seq_along(parts)) {
    if (!identical(names(parts[[k]]), ref))
      stop(journals$file[k], " の列が他のファイルとそろっていません")
    if (!all(parts[[k]]$journal == journals$journal[k]))
      stop(journals$file[k], " に別の誌の論文が含まれています")
  }
  df <- bind_rows(parts)
  if (anyDuplicated(df$id)) stop("論文IDが重複しています: ", paste(unique(df$id[duplicated(df$id)]), collapse = ", "))
  df
}

load_articles <- function(all_years = FALSE) {
  df <- read_article_files()
  df <- df |>
    mutate(survey_data = cat_A | cat_B,                       # 調査・統計データを用いた論文（分母2）
           type = factor(case_when(cat_B ~ TYPE_LEVELS[1], cat_A ~ TYPE_LEVELS[2],
                                   TRUE ~ TYPE_LEVELS[3]), levels = TYPE_LEVELS))
  if (!all_years) df <- df |> filter(year >= YEAR_MIN, year <= YEAR_MAX)
  df |>
    mutate(journal = factor(journal, levels = JOURNALS),
           period  = to_period(year))
}

# Wilson の95%信頼区間（小標本でも0–1をはみ出さない）
wilson_ci <- function(x, n, z = 1.96) {
  p <- x / n
  centre <- (p + z^2 / (2 * n)) / (1 + z^2 / n)
  half   <- z * sqrt(p * (1 - p) / n + z^2 / (4 * n^2)) / (1 + z^2 / n)
  list(lo = centre - half, hi = centre + half)
}

# 二次分析の割合を集計（group_vars ごと、4誌計の行も付ける）
share_table <- function(df, group_vars = character(0), flag = "cat_B",
                        add_pooled = TRUE) {
  summarise_fn <- function(d) {
    d |>
      summarise(n_empirical = n(),
                n_secondary = sum(.data[[flag]]),
                .groups = "drop")
  }
  by_j <- df |> group_by(across(all_of(c("journal", group_vars)))) |> summarise_fn()
  out  <- by_j |> mutate(journal = as.character(journal))
  if (add_pooled) {
    pooled <- df |> group_by(across(all_of(group_vars))) |> summarise_fn() |>
      mutate(journal = POOLED)
    out <- bind_rows(out, pooled)
  }
  ci <- wilson_ci(out$n_secondary, out$n_empirical)
  out |>
    mutate(share = n_secondary / n_empirical, ci_lo = ci$lo, ci_hi = ci$hi,
           journal = factor(journal, levels = c(JOURNALS, POOLED)))
}

# --- ggplot 共通テーマ ----------------------------------------------------------
theme_report <- function(base_size = 12) {
  theme_minimal(base_size = base_size, base_family = CJK_FONT) +
    theme(
      text               = element_text(color = INK),
      axis.text          = element_text(color = MUTED),
      axis.title         = element_text(color = MUTED, size = rel(0.9)),
      panel.grid.minor   = element_blank(),
      panel.grid.major.x = element_blank(),
      panel.grid.major.y = element_line(color = "#e6e6e3", linewidth = 0.4),
      plot.title         = element_text(face = "bold", size = rel(1.1)),
      plot.title.position = "plot",
      plot.caption       = element_text(color = MUTED, size = rel(0.75), hjust = 0),
      plot.caption.position = "plot",
      legend.position    = "top",
      legend.justification = "left",
      legend.title       = element_blank(),
      strip.text         = element_text(face = "bold", hjust = 0)
    )
}

# --- 2つの分母による B の割合 ------------------------------------------------------
# 分母1：実証研究全体（A+B+C+D）／分母2：調査・統計データを用いた論文（A または B）
DENOM_LABELS <- c(all = "実証研究全体に占める割合",
                  survey = "調査・統計データを用いた論文に占める割合")
share_both <- function(df, group_vars = character(0)) {
  bind_rows(
    share_table(df, group_vars, flag = "cat_B") |> mutate(denom = "all"),
    share_table(df |> filter(survey_data), group_vars, flag = "cat_B") |> mutate(denom = "survey")
  ) |>
    mutate(denom = factor(DENOM_LABELS[denom], levels = DENOM_LABELS))
}

# 図: 学会誌別の B の割合（2つの分母を左右に並べる、横棒）
#   対象誌の該当論文をすべて集計した全数集計なので、信頼区間は表示しない。
plot_share_by_journal <- function(tab, label_size = 3.4) {
  tab <- tab |> mutate(journal = factor(journal, levels = rev(c(JOURNALS, POOLED))),
                       label = sprintf("%.0f%%（%d/%d）", share * 100,
                                       n_secondary, n_empirical))
  ggplot(tab, aes(y = journal, x = share, fill = journal)) +
    geom_col(width = 0.62) +
    geom_text(aes(x = share + 0.02, label = label), hjust = 0,
              family = CJK_FONT, size = label_size, color = INK) +
    facet_wrap(~ denom, nrow = 1) +
    scale_fill_manual(values = JOURNAL_COLORS, guide = "none") +
    scale_x_continuous(labels = label_percent(accuracy = 1),
                       limits = c(0, 1.12), breaks = seq(0, 1, 0.25),
                       expand = expansion(mult = c(0, 0))) +
    labs(x = "B（公開データの二次利用）を含む論文の割合", y = NULL,
         caption = paste0("括弧内は Bを含む論文数 / 分母の論文数（1998–2024年）。",
                          "右は、A（自ら収集）またはB（公開データの二次利用）に当たる論文を分母とする。")) +
    theme_report(11) +
    theme(panel.grid.major.x = element_line(color = "#e6e6e3", linewidth = 0.4),
          panel.grid.major.y = element_blank(), panel.spacing.x = unit(1.4, "lines"))
}

# 図: 4年区切りの B の割合の推移（2つの分母を左右に、4誌計を強調）
plot_share_trend <- function(tab) {
  ggplot(tab, aes(x = period, y = share, group = journal,
                  color = journal, shape = journal)) +
    geom_line(data = ~ filter(.x, journal != POOLED), linewidth = 0.6, alpha = 0.85) +
    geom_point(data = ~ filter(.x, journal != POOLED), size = 2.2) +
    geom_line(data = ~ filter(.x, journal == POOLED), linewidth = 1.5) +
    geom_point(data = ~ filter(.x, journal == POOLED), size = 3.2,
               fill = "white", stroke = 1.3) +
    facet_wrap(~ denom, nrow = 1) +
    scale_color_manual(values = JOURNAL_COLORS) +
    scale_shape_manual(values = JOURNAL_SHAPES) +
    scale_y_continuous(labels = label_percent(accuracy = 1),
                       limits = c(0, 1), breaks = seq(0, 1, 0.2)) +
    labs(x = NULL, y = "B（公開データの二次利用）を含む論文の割合") +
    theme_report(11) +
    theme(axis.text.x = element_text(angle = 40, hjust = 1, size = rel(0.85)),
          panel.spacing.x = unit(1.4, "lines"))
}

# 図: 実証研究の構成（A〜Dの排他的な類型、学会誌別の100%積み上げ）
plot_composition <- function(df, label_size = 3.3) {
  tab <- bind_rows(df |> mutate(journal = as.character(journal)),
                   df |> mutate(journal = POOLED)) |>
    count(journal, type) |>
    group_by(journal) |> mutate(share = n / sum(n)) |> ungroup() |>
    mutate(journal = factor(journal, levels = rev(c(JOURNALS, POOLED))),
           type = factor(type, levels = rev(TYPE_LEVELS)))
  ggplot(tab, aes(y = journal, x = share, fill = type)) +
    geom_col(width = 0.62, color = "white", linewidth = 0.5) +
    geom_text(aes(label = ifelse(share >= 0.06, sprintf("%.0f%%", share * 100), "")),
              position = position_stack(vjust = 0.5), family = CJK_FONT, size = label_size,
              color = ifelse(tab$type == TYPE_LEVELS[1], "white", INK)) +
    scale_fill_manual(values = TYPE_COLORS, breaks = TYPE_LEVELS) +
    scale_x_continuous(labels = label_percent(accuracy = 1), expand = expansion(mult = c(0, 0.01))) +
    labs(x = "実証研究に占める割合", y = NULL,
         caption = "「公開データを利用（B）」はA・Cとの併用を含む。「自ら収集したデータのみ（A）」は資料・記録（C）との併用を含む。") +
    theme_report(11) +
    theme(panel.grid.major.y = element_blank())
}

# --- 1年あたりの実証研究論文数 -------------------------------------------------
# 区分の年数が異なる（最後の区分 2022–2024 は3年間）ため、論文数をそのまま比べず、
# 区分内の論文数を区分の年数で割った「1年あたりの論文数」を使う
# （4年区分では 論文数 ÷ 4、最後の区分では 論文数 ÷ 3）。
# 集計対象の年次は4誌でそろえているので、4誌計は4誌の論文数の合計 ÷ 年数
# （＝各誌の1年あたり論文数の合計）に等しい。
per_year_table <- function(df) {
  grid <- expand.grid(journal = factor(JOURNALS, levels = JOURNALS),
                      period  = factor(PERIOD_LABELS, levels = PERIOD_LABELS))
  cnt <- df |>
    group_by(journal, period) |>
    summarise(n_empirical = n(), n_B = sum(type == TYPE_LEVELS[1]),
              n_A = sum(type == TYPE_LEVELS[2]), n_CD = sum(type == TYPE_LEVELS[3]),
              .groups = "drop")
  vars <- c("n_empirical", "n_B", "n_A", "n_CD")
  by_j <- grid |>
    left_join(cnt, by = c("journal", "period")) |>
    mutate(across(all_of(vars), \(x) coalesce(x, 0L)),
           journal = as.character(journal))
  pooled <- by_j |>
    group_by(period) |>
    summarise(across(all_of(vars), sum), .groups = "drop") |>
    mutate(journal = POOLED)
  bind_rows(by_j, pooled) |>
    mutate(n_years  = unname(PERIOD_YEARS[as.character(period)]),
           per_year = n_empirical / n_years,
           B_py = n_B / n_years, A_py = n_A / n_years, CD_py = n_CD / n_years,
           journal  = factor(journal, levels = c(JOURNALS, POOLED))) |>
    arrange(journal, period)
}

# 図: 1年あたり実証研究論文数（B を含む / A を含む / C・D のみ の積み上げ）
#   facet = TRUE で学会誌別の小さな複数図、FALSE で4誌計のみ
plot_per_year <- function(tab, facet = FALSE, label_size = if (facet) 3 else 3.8) {
  sub  <- tab |> filter(if (facet) journal != POOLED else journal == POOLED)
  long <- sub |>
    pivot_longer(c(CD_py, A_py, B_py), names_to = "type", values_to = "value") |>
    mutate(type = factor(type, levels = c("CD_py", "A_py", "B_py"),
                         labels = rev(TYPE_LEVELS)))
  p <- ggplot(long, aes(x = period, y = value)) +
    geom_col(aes(fill = type), width = 0.68, color = "white", linewidth = 0.6) +
    geom_text(data = sub, aes(y = per_year, label = sprintf("%.1f", per_year)),
              vjust = -0.5, family = CJK_FONT, size = label_size,
              color = INK) +
    scale_fill_manual(values = TYPE_COLORS, breaks = TYPE_LEVELS) +
    scale_y_continuous(expand = expansion(mult = c(0, 0.12))) +
    labs(x = NULL, y = "1年あたりの実証研究論文数（本）") +
    theme_report(if (facet) 11 else 12)
  if (facet) {
    p <- p + facet_wrap(~ journal, ncol = 2) +
      theme(axis.text.x = element_text(angle = 40, hjust = 1, size = rel(0.85)))
  } else {
    p <- p + theme(axis.text.x = element_text(size = rel(0.95)))
  }
  p
}

# 図: B の内訳（B1〜B4、B を含む論文に占める割合、複数該当あり）
plot_b_detail <- function(df, label_size = 3.2) {
  bb <- df |> filter(cat_B)
  f <- function(d) d |> summarise(n = n(), across(all_of(names(B_LABELS)), mean))
  tab <- bind_rows(bb |> group_by(journal) |> f() |> mutate(journal = as.character(journal)),
                   bb |> f() |> mutate(journal = POOLED)) |>
    mutate(journal = factor(journal, levels = rev(c(JOURNALS, POOLED)))) |>
    pivot_longer(all_of(names(B_LABELS)), names_to = "b", values_to = "share") |>
    mutate(b = factor(B_LABELS[b], levels = B_LABELS))
  ggplot(tab, aes(y = journal, x = share, fill = b)) +
    geom_col(width = 0.62) +
    geom_text(aes(label = sprintf("%.0f%%", share * 100)), hjust = -0.15,
              family = CJK_FONT, size = label_size, color = INK) +
    facet_wrap(~ b, nrow = 1) +
    scale_fill_manual(values = c("#1d4e89", "#6da7ec", "#2f9e8f", "#b8bcc4"), guide = "none") +
    scale_x_continuous(labels = label_percent(accuracy = 1), limits = c(0, 1.05),
                       breaks = c(0, 0.5, 1)) +
    labs(x = "Bを含む論文に占める割合（複数該当あり）", y = NULL) +
    theme_report(10.5) +
    theme(panel.grid.major.x = element_line(color = "#e6e6e3", linewidth = 0.4),
          panel.grid.major.y = element_blank(), panel.spacing.x = unit(1, "lines"))
}

fmt_pct <- function(x, d = 1) sprintf(paste0("%.", d, "f%%"), x * 100)

# --- SSJDA の実績（スライドの背景説明用） ------------------------------------------
# data/ssjda_stats.csv は SSJDA ホームページの寄託・利用統計
# （https://csrda.iss.u-tokyo.ac.jp/infrastructure/ssjda/stat/）の公表値。
# 新しい年度の値は1行追加すれば図に反映される。
SSJDA_STATS_PATH <- "data/ssjda_stats.csv"
plot_ssjda_kpi <- function(path = SSJDA_STATS_PATH, label_size = 5) {
  st <- read_csv(path, show_col_types = FALSE)
  lab <- c(cumulative_datasets = "累積公開データセット数",
           applicant_researchers = "利用申請研究者数")
  long <- st |>
    select(year, all_of(names(lab))) |>
    pivot_longer(-year, names_to = "kpi", values_to = "value") |>
    mutate(kpi = factor(lab[kpi], levels = lab))
  ends <- long |> group_by(kpi) |> filter(year == max(year)) |> ungroup() |>
    mutate(txt = paste0(comma(value), "（", year, "年度）"))
  # 1998年度の値：線と重ならないよう、各パネルの左上の空いた所に置き、引き出し線で始点と結ぶ
  starts <- long |> group_by(kpi) |>
    mutate(y_lab = max(value) * 0.5) |>
    filter(year == min(year)) |> ungroup() |>
    mutate(txt = paste0(comma(value), "（", year, "年度）"))
  ggplot(long, aes(year, value, color = kpi)) +
    geom_segment(data = starts, aes(x = year, xend = year, y = y_lab * 0.94, yend = value),
                 linewidth = 0.5, linetype = "dotted", show.legend = FALSE) +
    geom_line(linewidth = 1.3) +
    geom_point(size = 2) +
    geom_point(data = ends, size = 3.6) +
    geom_point(data = starts, size = 3.6) +
    geom_text(data = ends, aes(label = txt), hjust = 1.05, vjust = -1.1,
              family = CJK_FONT, size = label_size, show.legend = FALSE) +
    geom_text(data = starts, aes(y = y_lab, label = txt), hjust = 0.1, vjust = 0,
              family = CJK_FONT, size = label_size, show.legend = FALSE) +
    facet_wrap(~ kpi, nrow = 1, scales = "free_y") +
    scale_color_manual(values = setNames(c("#1d4e89", "#c96a2e"), lab), guide = "none") +
    scale_x_continuous(breaks = seq(2000, 2025, 5), expand = expansion(mult = c(0.03, 0.03))) +
    scale_y_continuous(labels = label_comma(), limits = c(0, NA),
                       expand = expansion(mult = c(0, 0.18))) +
    labs(x = "年度", y = NULL) +
    theme_report(11) +
    theme(panel.spacing.x = unit(2.5, "lines"))
}
