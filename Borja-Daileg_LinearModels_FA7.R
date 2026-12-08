# ------------------------------------------------------------------------------
# APM1205 - Linear Models: Formative Assessment 7 (FA7)
# Script: FA7_Linear_Models.R
# Dataset: UCI Concrete Compressive Strength Dataset
#          (data/Concrete_Compressive_Strength_Dataset.xlsx)
# Output: Formatted PNG & CSV Tables (Tables 1 to 17), Colored Figures 1 to 7
# ------------------------------------------------------------------------------

# Cross-Platform Project Root Resolution
# Uses current directory if already inside a repo containing data/; otherwise Downloads/FA7
resolve_project_root <- function() {
  if (file.exists(file.path("data", "Concrete_Compressive_Strength_Dataset.xlsx"))) {
    return(invisible(getwd()))
  }
  
  if (.Platform$OS.type == "windows") {
    user_home <- Sys.getenv("USERPROFILE")
    if (!nzchar(user_home)) user_home <- normalizePath("~", winslash = "/", mustWork = FALSE)
  } else {
    user_home <- Sys.getenv("HOME")
    if (!nzchar(user_home)) user_home <- path.expand("~")
  }
  
  fa7_dir <- file.path(user_home, "Downloads", "FA7")
  dir.create(fa7_dir, recursive = TRUE, showWarnings = FALSE)
  setwd(fa7_dir)
  return(invisible(getwd()))
}

resolve_project_root()
cat("Active Project Root Directory:", normalizePath(getwd(), winslash = "/"), "\n")

# Dependencies & Directory Setup
required_pkgs <- c("tidyverse", "readxl", "writexl", "gridExtra", "grid")
for (p in required_pkgs) {
  if (!suppressWarnings(require(p, character.only = TRUE, quietly = TRUE))) {
    install.packages(p, repos = "https://cloud.r-project.org", quiet = TRUE)
    suppressWarnings(library(p, character.only = TRUE))
  }
}

dir.create(file.path("output", "figures"), recursive = TRUE, showWarnings = FALSE)
dir.create(file.path("output", "tables"),  recursive = TRUE, showWarnings = FALSE)
dir.create("data",                         recursive = TRUE, showWarnings = FALSE)

# Helper Function: Format p-values cleanly
fmt_p <- function(p) {
  ifelse(p < 0.0001, "< 0.0001", sprintf("%.4f", p))
}

# Helper Function: Export Tables as High-Resolution PNG Images
save_table_png <- function(df, filename, title = "") {
  df_clean <- df
  if (is.matrix(df_clean)) df_clean <- as.data.frame(df_clean)
  
  num_cols <- sapply(df_clean, is.numeric)
  df_clean[num_cols] <- lapply(df_clean[num_cols], function(x) {
    ifelse(is.na(x), "",
           ifelse(abs(x) < 0.0001 & x != 0, formatC(x, format = "e", digits = 2), round(x, 4)))
  })
  
  theme <- gridExtra::ttheme_default(
    core = list(
      fg_params = list(fontsize = 10, hjust = 0.5, x = 0.5),
      bg_params = list(fill = c("#f8f9fa", "#ffffff"))
    ),
    colhead = list(
      fg_params = list(fontsize = 11, fontface = "bold", col = "white"),
      bg_params = list(fill = "#2c3e50")
    )
  )
  
  table_grob <- gridExtra::tableGrob(df_clean, rows = NULL, theme = theme)
  
  if (nzchar(title)) {
    title_grob <- grid::textGrob(title, gp = grid::gpar(fontsize = 12, fontface = "bold"))
    table_grob <- gridExtra::arrangeGrob(table_grob, top = title_grob, padding = grid::unit(1.2, "line"))
  }
  
  col_widths <- vapply(seq_along(df_clean), function(j) {
    max(nchar(names(df_clean)[j]), max(nchar(as.character(df_clean[[j]])), na.rm = TRUE))
  }, numeric(1))
  img_width  <- max(7.5, ncol(df_clean) * 1.55, sum(pmax(10, col_widths)) * 0.115)
  img_height <- max(2.5, (nrow(df_clean) + 2) * 0.45)
  
  png(filename, width = img_width, height = img_height, units = "in", res = 300)
  grid::grid.draw(table_grob)
  dev.off()
}

# ------------------------------------------------------------------------------
# PART 1: Dataset Preparation & Initial Full Model Specification (Tables 1-5, Figs 1-2)
# ------------------------------------------------------------------------------
xlsx_dataset_path <- file.path("data", "Concrete_Compressive_Strength_Dataset.xlsx")

if (file.exists(xlsx_dataset_path)) {
  sheets <- excel_sheets(xlsx_dataset_path)
  target_sheet <- if ("Full_Dataset" %in% sheets) "Full_Dataset" else 1
  concrete <- as.data.frame(read_excel(xlsx_dataset_path, sheet = target_sheet))[, 1:9]
  cat("Loaded local dataset from:", normalizePath(xlsx_dataset_path, winslash = "/"), "\n")
} else {
  uci_zip_url <- paste0(
    "https://", "archive.ics.uci.edu",
    "/static/public/165/concrete+compressive+strength.zip"
  )
  zip_temp <- tempfile(fileext = ".zip")
  tmp_dir  <- tempdir()
  download.file(uci_zip_url, destfile = zip_temp, mode = "wb", quiet = TRUE)
  unzip(zip_temp, files = "Concrete_Data.xls", exdir = tmp_dir)
  raw_df <- read_excel(file.path(tmp_dir, "Concrete_Data.xls"))
  unlink(c(zip_temp, file.path(tmp_dir, "Concrete_Data.xls")))
  concrete <- as.data.frame(raw_df)[, 1:9]
  cat("Local dataset not found; downloaded Concrete_Data.xls from UCI repository.\n")
}

# Standardize concise, clean variable names
colnames(concrete) <- c(
  "Cement", "Slag", "FlyAsh", "Water",
  "Superplasticizer", "CoarseAgg", "FineAgg", "Age", "Strength"
)

predictors <- c(
  "Cement", "Slag", "FlyAsh", "Water",
  "Superplasticizer", "CoarseAgg", "FineAgg", "Age"
)
pred_abbr <- c(
  Cement = "Cem", Slag = "Slag", FlyAsh = "FA", Water = "Wat",
  Superplasticizer = "SP", CoarseAgg = "CA", FineAgg = "FAg", Age = "Age"
)

# Pre-selection 50/50 random split (fixed seed = 1205 for reproducibility)
set.seed(1205)
n_total   <- nrow(concrete)
train_idx <- sample(seq_len(n_total), size = floor(0.5 * n_total), replace = FALSE)

train_data <- concrete[train_idx, ]
val_data   <- concrete[-train_idx, ]
n_train    <- nrow(train_data)
n_val      <- nrow(val_data)

# Only create the compiled Excel dataset if it does not already exist in data/
if (!file.exists(xlsx_dataset_path)) {
  concrete_full_tagged <- concrete %>%
    mutate(Split = ifelse(row_number() %in% train_idx, "Training", "Validation"))
  
  var_dict <- data.frame(
    Variable_Code = c(
      "Strength", "Cement", "Slag", "FlyAsh",
      "Water", "Superplasticizer", "CoarseAgg", "FineAgg", "Age"
    ),
    Original_UCI_Name = c(
      "Concrete compressive strength", "Cement (component 1)",
      "Blast Furnace Slag (component 2)", "Fly Ash (component 3)",
      "Water (component 4)", "Superplasticizer (component 5)",
      "Coarse Aggregate (component 6)", "Fine Aggregate (component 7)", "Age"
    ),
    Role   = c("Response (Y)", rep("Explanatory (X)", 8)),
    Units  = c("MPa", rep("kg/m^3", 7), "Days (1-365)"),
    Source = rep("UCI Machine Learning Repository (Yeh, 1998; DOI: 10.24432/C5PK67)", 9)
  )
  
  write_xlsx(
    list(
      Full_Dataset        = concrete_full_tagged,
      Training_515        = train_data,
      Validation_515      = val_data,
      Variable_Dictionary = var_dict
    ),
    path = xlsx_dataset_path
  )
  cat("Compiled Excel dataset saved to:", normalizePath(xlsx_dataset_path, winslash = "/"), "\n")
}

cat(sprintf("Dataset ready (N = %d; Train = %d, Validation = %d)\n", n_total, n_train, n_val))

# Table 1: Variables Included in the Concrete Compressive Strength Dataset
model_components <- data.frame(
  Code = c(
    "Strength (Y)", "Cement (X1)", "Slag (X2)", "FlyAsh (X3)",
    "Water (X4)", "Superplasticizer (X5)", "CoarseAgg (X6)",
    "FineAgg (X7)", "Age (X8)"
  ),
  Original = c(
    "Concrete compressive strength", "Cement (component 1)",
    "Blast Furnace Slag (component 2)", "Fly Ash (component 3)",
    "Water (component 4)", "Superplasticizer (component 5)",
    "Coarse Aggregate (component 6)", "Fine Aggregate (component 7)",
    "Age"
  ),
  Role  = c("Response", rep("Explanatory", 8)),
  Units = c("MPa", rep("kg/m^3", 7), "Days (1-365)")
)

write.csv(model_components, file.path("output", "tables", "table1_model_components.csv"), row.names = FALSE)
save_table_png(model_components, file.path("output", "tables", "table1_model_components.png"),
               title = "Table 1: Variables Included in the Concrete Compressive Strength Dataset (N = 1,030)")

# Table 2: Descriptive Statistics (Training Subsample, n = 515)
desc_stats <- train_data %>%
  pivot_longer(everything(), names_to = "Variable", values_to = "Value") %>%
  group_by(Variable) %>%
  summarise(
    Missing = sum(is.na(Value)),
    Mean    = mean(Value),
    SD      = sd(Value),
    Min     = min(Value),
    Median  = median(Value),
    Max     = max(Value),
    .groups = "drop"
  ) %>%
  mutate(Variable = factor(Variable, levels = colnames(concrete))) %>%
  arrange(Variable) %>%
  as.data.frame()

write.csv(desc_stats, file.path("output", "tables", "table2_descriptive_stats.csv"), row.names = FALSE)
save_table_png(desc_stats, file.path("output", "tables", "table2_descriptive_stats.png"),
               title = "Table 2: Descriptive Statistics of All Nine Variables (Training Subsample, n = 515)")

# Table 3: Pre-Selection Random Sample Split Summary
split_summary <- data.frame(
  Subsample  = c("Training / Exploratory", "Validation / Confirmatory", "Total"),
  n          = c(n_train, n_val, n_total),
  Proportion = sprintf("%.1f%%", c(n_train, n_val, n_total) / n_total * 100),
  Role       = c("Used in Parts 1-5", "Untouched until Part 6", "Complete UCI Dataset")
)

write.csv(split_summary, file.path("output", "tables", "table3_split_summary.csv"), row.names = FALSE)
save_table_png(split_summary, file.path("output", "tables", "table3_split_summary.png"),
               title = "Table 3: Pre-Selection Random Sample Split Summary (Seed = 1205)")

# Figure 1: Faceted Scatterplots of Strength vs. All Eight Predictors (Training Subsample)
train_long <- train_data %>%
  pivot_longer(cols = all_of(predictors), names_to = "Predictor", values_to = "Value") %>%
  mutate(Predictor = factor(Predictor, levels = predictors))

fig1 <- ggplot(train_long, aes(x = Value, y = Strength)) +
  geom_point(alpha = 0.35, size = 1.2, color = "#2c7bb6") +
  geom_smooth(method = "lm", formula = y ~ x, se = FALSE, color = "#d7191c", linewidth = 0.85) +
  geom_smooth(method = "loess", formula = y ~ x, se = FALSE, color = "#1b9e77", linetype = "dashed", linewidth = 0.85) +
  facet_wrap(~ Predictor, scales = "free_x", ncol = 4) +
  theme_minimal(base_size = 11) +
  labs(
    title = "Strength vs. Each Explanatory Variable (Red: Linear Fit; Green Dashed: LOESS)",
    x = "Predictor Value",
    y = "Compressive Strength (MPa)"
  )
ggsave(file.path("output", "figures", "fig1_eda_scatter_all.png"),
       plot = fig1, width = 10, height = 6.5, dpi = 300, bg = "white")

# Figure 2: Pairwise Pearson Correlation Heatmap (Training Subsample)
cor_mat <- cor(train_data)
cor_df  <- as.data.frame(as.table(cor_mat))
colnames(cor_df) <- c("Var1", "Var2", "Correlation")

fig2 <- ggplot(cor_df, aes(x = Var1, y = Var2, fill = Correlation)) +
  geom_tile(color = "white") +
  geom_text(aes(label = sprintf("%.2f", Correlation)), size = 3.2) +
  scale_fill_gradient2(
    low = "#2c7bb6", mid = "white", high = "#d7191c",
    midpoint = 0, limits = c(-1, 1)
  ) +
  theme_minimal(base_size = 11) +
  theme(
    axis.text.x = element_text(angle = 45, hjust = 1),
    axis.title  = element_blank()
  ) +
  labs(fill = "r", title = "Correlation Matrix of Concrete Mixture Variables (Training Subsample)")
ggsave(file.path("output", "figures", "fig2_correlation_heatmap.png"),
       plot = fig2, width = 8, height = 6.2, dpi = 300, bg = "white")

# Full Multiple Linear Regression Model on Training Subsample
full_model <- lm(
  Strength ~ Cement + Slag + FlyAsh + Water +
    Superplasticizer + CoarseAgg + FineAgg + Age,
  data = train_data
)

full_sum  <- summary(full_model)
full_coef <- coef(full_sum)
f_full    <- full_sum$fstatistic
p_full    <- pf(f_full[1], f_full[2], f_full[3], lower.tail = FALSE)

# Table 4: OLS Parameter Estimates for the Full Model
full_coef_tbl <- data.frame(
  Term      = rownames(full_coef),
  Estimate  = round(full_coef[, 1], 4),
  Std_Error = round(full_coef[, 2], 4),
  t_value   = round(full_coef[, 3], 3),
  p_value   = fmt_p(full_coef[, 4]),
  row.names = NULL
)

write.csv(full_coef_tbl, file.path("output", "tables", "table4_full_model_coefficients.csv"), row.names = FALSE)
save_table_png(full_coef_tbl, file.path("output", "tables", "table4_full_model_coefficients.png"),
               title = "Table 4: OLS Parameter Estimates for the Full Model (Training Subsample, n = 515)")

# Table 5: Overall Fit Summary of the Full Model
full_fit_tbl <- data.frame(
  Metric = c(
    "Multiple R-squared",
    "Adjusted R-squared",
    "Residual Standard Error (MPa)",
    "Residual Degrees of Freedom",
    "Overall F-statistic",
    "Overall F p-value"
  ),
  Value = c(
    sprintf("%.4f", full_sum$r.squared),
    sprintf("%.4f", full_sum$adj.r.squared),
    sprintf("%.4f", full_sum$sigma),
    sprintf("%d", full_sum$df[2]),
    sprintf("%.2f (df1 = %d, df2 = %d)", f_full[1], f_full[2], f_full[3]),
    fmt_p(p_full)
  )
)

write.csv(full_fit_tbl, file.path("output", "tables", "table5_full_model_fit.csv"), row.names = FALSE)
save_table_png(full_fit_tbl, file.path("output", "tables", "table5_full_model_fit.png"),
               title = "Table 5: Overall Fit Summary of the Full Multiple Linear Regression Model")

# ------------------------------------------------------------------------------
# PART 2: Comparison of Model Selection Criteria & All-Subsets Enumeration (Table 6)
# ------------------------------------------------------------------------------
sigma2_full <- full_sum$sigma^2

# Enumerate all 2^8 = 256 possible predictor subsets (including intercept-only)
subset_grid <- expand.grid(rep(list(c(0, 1)), length(predictors)))
colnames(subset_grid) <- predictors
stopifnot(nrow(subset_grid) == 256)

results_list <- vector("list", nrow(subset_grid))

for (i in seq_len(nrow(subset_grid))) {
  selected <- predictors[as.logical(unlist(subset_grid[i, ]))]
  k <- length(selected)
  p <- k + 1
  K <- k + 2
  
  if (k == 0) {
    form_str  <- "Strength ~ 1"
    pred_str  <- "(Intercept only)"
    short_str <- "(Intercept)"
  } else {
    form_str  <- paste("Strength ~", paste(selected, collapse = " + "))
    pred_str  <- paste(selected, collapse = ", ")
    short_str <- paste(pred_abbr[selected], collapse = ", ")
  }
  
  fit   <- lm(as.formula(form_str), data = train_data)
  s_fit <- summary(fit)
  rss   <- sum(residuals(fit)^2)
  
  aic_val  <- AIC(fit)
  aicc_val <- aic_val + (2 * K * (K + 1)) / (n_train - K - 1)
  bic_val  <- BIC(fit)
  cp_val   <- (rss / sigma2_full) - (n_train - 2 * p)
  
  results_list[[i]] <- data.frame(
    Model_ID   = i,
    Size_k     = k,
    p_param    = p,
    Predictors = pred_str,
    Pred_Short = short_str,
    Formula    = form_str,
    RSS        = rss,
    R2         = s_fit$r.squared,
    Adj_R2     = s_fit$adj.r.squared,
    Cp         = cp_val,
    Cp_minus_p = cp_val - p,
    AIC        = aic_val,
    AICc       = aicc_val,
    BIC        = bic_val,
    stringsAsFactors = FALSE
  )
}

all_models <- bind_rows(results_list) %>%
  mutate(Delta_BIC = BIC - min(BIC)) %>%
  arrange(BIC)

# Save complete 256-model enumeration to output/tables/
write.csv(all_models, file.path("output", "tables", "all_subsets_256_models.csv"), row.names = FALSE)

# Table 6: Preferred Candidate Models Across Five Selection Criteria
best_adjr2 <- all_models %>% slice_max(Adj_R2, n = 1, with_ties = FALSE)
best_cp    <- all_models %>% slice_min(Cp, n = 1, with_ties = FALSE)
best_aic   <- all_models %>% slice_min(AIC, n = 1, with_ties = FALSE)
best_aicc  <- all_models %>% slice_min(AICc, n = 1, with_ties = FALSE)
best_bic   <- all_models %>% slice_min(BIC, n = 1, with_ties = FALSE)

criteria_comp <- bind_rows(
  best_adjr2 %>% mutate(Criterion = "Adjusted R^2", Goal = "Maximize"),
  best_cp    %>% mutate(Criterion = "Mallows' Cp",  Goal = "Minimize"),
  best_aic   %>% mutate(Criterion = "AIC",          Goal = "Minimize"),
  best_aicc  %>% mutate(Criterion = "AICc",         Goal = "Minimize"),
  best_bic   %>% mutate(Criterion = "BIC",          Goal = "Minimize")
) %>%
  select(Criterion, Goal, k = Size_k, Adj_R2, Cp, AIC, AICc, BIC, Predictors = Pred_Short) %>%
  as.data.frame()

write.csv(criteria_comp, file.path("output", "tables", "table6_criteria_comparison.csv"), row.names = FALSE)
save_table_png(criteria_comp, file.path("output", "tables", "table6_criteria_comparison.png"),
               title = "Table 6: Preferred Candidate Models Across Five Selection Criteria (Training Subsample)")

# ------------------------------------------------------------------------------
# PART 3: All-Subsets Regression & BIC Selection (Tables 7-9, Figure 3)
# ------------------------------------------------------------------------------

# Table 7: Best-Performing Model (Lowest BIC) for Each Model Size (k = 0 to 8)
best_by_size <- all_models %>%
  group_by(Size_k) %>%
  slice_min(BIC, n = 1, with_ties = FALSE) %>%
  ungroup() %>%
  arrange(Size_k)

best_by_size_tbl <- best_by_size %>%
  select(Size_k, Best_Predictors = Pred_Short, R2, Adj_R2, Cp, BIC, Delta_BIC) %>%
  as.data.frame()

write.csv(best_by_size_tbl, file.path("output", "tables", "table7_best_by_size.csv"), row.names = FALSE)
save_table_png(best_by_size_tbl, file.path("output", "tables", "table7_best_by_size.png"),
               title = "Table 7: Best-Performing Model (Lowest BIC) for Each Model Size (k = 0 to 8)")

# Figure 3: Minimum BIC Across Model Sizes k = 0 to 8
fig3 <- ggplot(best_by_size, aes(x = Size_k, y = BIC)) +
  geom_line(color = "#2c7bb6", linewidth = 1) +
  geom_point(size = 3, color = "#2c7bb6") +
  geom_point(
    data = best_by_size %>% slice_min(BIC, n = 1),
    aes(x = Size_k, y = BIC), color = "#d7191c", size = 4.5
  ) +
  scale_x_continuous(breaks = 0:8) +
  theme_minimal(base_size = 11) +
  labs(
    title = "Best BIC Across Model Sizes (All-Subsets Regression)",
    subtitle = "Red point denotes the global minimum BIC model",
    x = "Model Size (Number of Predictors, k)",
    y = "BIC"
  )
ggsave(file.path("output", "figures", "fig3_bic_by_size.png"),
       plot = fig3, width = 7.5, height = 4.5, dpi = 300, bg = "white")

# Table 8: Leading Candidate Models Ranked by BIC
competing_bic2 <- all_models %>% filter(Delta_BIC <= 2)
occam_models   <- all_models %>% filter(Delta_BIC <= 6)

top_n_show <- max(10, nrow(occam_models))
top_table  <- all_models %>%
  slice_head(n = top_n_show) %>%
  mutate(
    Evidence_Tier = case_when(
      Delta_BIC == 0 ~ "Best BIC",
      Delta_BIC <= 2 ~ "Competing (<= 2)",
      Delta_BIC <= 6 ~ "Occam's Window (<= 6)",
      TRUE           ~ "Weak (> 6)"
    )
  ) %>%
  select(k = Size_k, Selected_Predictors = Pred_Short, Adj_R2, BIC, Delta_BIC, Evidence_Tier) %>%
  as.data.frame()

write.csv(top_table, file.path("output", "tables", "table8_leading_bic_models.csv"), row.names = FALSE)
save_table_png(top_table, file.path("output", "tables", "table8_leading_bic_models.png"),
               title = "Table 8: Leading Candidate Models Ranked by BIC (Training Subsample)")

# Table 9: Consistency of Explanatory Variables Across Competitive BIC Models
grid_d2 <- subset_grid[competing_bic2$Model_ID, , drop = FALSE]
grid_d6 <- subset_grid[occam_models$Model_ID, , drop = FALSE]

pred_freq <- data.frame(
  Predictor      = predictors,
  Count_Delta2   = colSums(grid_d2),
  Percent_Delta2 = round(100 * colMeans(grid_d2), 1),
  Count_Delta6   = colSums(grid_d6),
  Percent_Delta6 = round(100 * colMeans(grid_d6), 1),
  row.names      = NULL
)

write.csv(pred_freq, file.path("output", "tables", "table9_predictor_consistency.csv"), row.names = FALSE)
save_table_png(pred_freq, file.path("output", "tables", "table9_predictor_consistency.png"),
               title = "Table 9: Consistency of Explanatory Variables Across Competitive BIC Models")

# ------------------------------------------------------------------------------
# PART 4: Bayesian Model Averaging (Tables 10-12, Figures 4-5)
# ------------------------------------------------------------------------------

# Table 10: Retained Models in Occam's Window (Delta BIC <= 6) and Posterior Weights
bma_models <- occam_models %>%
  mutate(
    Raw_Weight  = exp(-0.5 * Delta_BIC),
    Post_Weight = Raw_Weight / sum(Raw_Weight)
  )

bma_weights_tbl <- bma_models %>%
  select(k = Size_k, Predictors = Pred_Short, BIC, Delta_BIC, Posterior_Weight = Post_Weight) %>%
  as.data.frame()

write.csv(bma_weights_tbl, file.path("output", "tables", "table10_occams_window_weights.csv"), row.names = FALSE)
save_table_png(bma_weights_tbl, file.path("output", "tables", "table10_occams_window_weights.png"),
               title = "Table 10: Retained Models in Occam's Window (Delta BIC <= 6) and Posterior Weights")

# Fit each retained model to extract estimates, variances, and predictions
n_bma     <- nrow(bma_models)
all_terms <- c("(Intercept)", predictors)

coef_mat <- matrix(0, nrow = n_bma, ncol = length(all_terms), dimnames = list(NULL, all_terms))
var_mat  <- matrix(0, nrow = n_bma, ncol = length(all_terms), dimnames = list(NULL, all_terms))
inc_mat  <- matrix(0, nrow = n_bma, ncol = length(all_terms), dimnames = list(NULL, all_terms))
pred_mat <- matrix(0, nrow = n_train, ncol = n_bma)

for (j in seq_len(n_bma)) {
  fit_j   <- lm(as.formula(bma_models$Formula[j]), data = train_data)
  s_j     <- summary(fit_j)$coefficients
  terms_j <- rownames(s_j)
  
  coef_mat[j, terms_j] <- s_j[, "Estimate"]
  var_mat[j, terms_j]  <- s_j[, "Std. Error"]^2
  inc_mat[j, terms_j]  <- 1
  pred_mat[, j]        <- predict(fit_j, newdata = train_data)
}

w             <- bma_models$Post_Weight
pip           <- as.numeric(crossprod(w, inc_mat))
bma_beta      <- as.numeric(crossprod(w, coef_mat))
bma_var       <- sapply(seq_along(all_terms), function(m) {
  sum(w * (var_mat[, m] + (coef_mat[, m] - bma_beta[m])^2))
})
bma_se        <- sqrt(bma_var)
bma_cond_beta <- ifelse(pip > 0, bma_beta / pip, 0)

# Best single BIC model coefficients for direct comparison
best_bic_fit   <- lm(as.formula(best_bic$Formula), data = train_data)
best_bic_coefs <- setNames(rep(0, length(all_terms)), all_terms)
best_bic_coefs[names(coef(best_bic_fit))] <- coef(best_bic_fit)

# Table 11: Posterior Inclusion Probabilities (PIP) and BMA Estimates vs. Best BIC
bma_summary <- data.frame(
  Term         = all_terms,
  PIP          = pip,
  BMA_Est      = bma_beta,
  BMA_SE       = bma_se,
  Cond_Est     = bma_cond_beta,
  Best_BIC_Est = as.numeric(best_bic_coefs),
  row.names    = NULL
)

write.csv(bma_summary, file.path("output", "tables", "table11_bma_coefficients_pip.csv"), row.names = FALSE)
save_table_png(bma_summary, file.path("output", "tables", "table11_bma_coefficients_pip.png"),
               title = "Table 11: Posterior Inclusion Probabilities (PIP) and BMA Estimates vs. Best BIC")

# Figure 4: Posterior Inclusion Probabilities (PIP) Bar Plot
pip_plot_df <- bma_summary %>%
  filter(Term != "(Intercept)") %>%
  arrange(PIP) %>%
  mutate(Term = factor(Term, levels = Term))

fig4 <- ggplot(pip_plot_df, aes(x = Term, y = PIP)) +
  geom_col(fill = "#2c7bb6", width = 0.65) +
  geom_hline(yintercept = 0.5, linetype = "dashed", color = "#d7191c") +
  geom_text(aes(label = sprintf("%.3f", PIP)), hjust = -0.15, size = 3.5) +
  coord_flip() +
  ylim(0, 1.12) +
  theme_minimal(base_size = 11) +
  labs(
    title = "Posterior Inclusion Probabilities (PIP) of Predictors",
    subtitle = "Dashed line marks PIP = 0.50 (median probability model threshold)",
    x = NULL,
    y = "Posterior Inclusion Probability (PIP)"
  )
ggsave(file.path("output", "figures", "fig4_bma_pip.png"),
       plot = fig4, width = 7.5, height = 4.5, dpi = 300, bg = "white")

# Table 12: Comparison of Training-Set Predictions: BMA vs. Single Best BIC Model
bma_pred      <- as.numeric(pred_mat %*% w)
best_bic_pred <- predict(best_bic_fit, newdata = train_data)
pred_diff     <- bma_pred - best_bic_pred

pred_comp <- data.frame(
  Metric = c(
    "Training RMSE - Single Best BIC Model (MPa)",
    "Training RMSE - BMA (MPa)",
    "Correlation between BMA & Best BIC Predictions",
    "Mean Absolute Difference |BMA - Best BIC| (MPa)",
    "Maximum Absolute Difference |BMA - Best BIC| (MPa)"
  ),
  Value = c(
    sqrt(mean((train_data$Strength - best_bic_pred)^2)),
    sqrt(mean((train_data$Strength - bma_pred)^2)),
    cor(bma_pred, best_bic_pred),
    mean(abs(pred_diff)),
    max(abs(pred_diff))
  )
)

write.csv(pred_comp, file.path("output", "tables", "table12_bma_vs_bestbic_predictions.csv"), row.names = FALSE)
save_table_png(pred_comp, file.path("output", "tables", "table12_bma_vs_bestbic_predictions.png"),
               title = "Table 12: Comparison of Training-Set Predictions: BMA vs. Single Best BIC")

# Figure 5: BMA vs. Single Best BIC Predictions Scatterplot
fig5 <- ggplot(data.frame(Best_BIC = best_bic_pred, BMA = bma_pred), aes(x = Best_BIC, y = BMA)) +
  geom_point(alpha = 0.55, color = "#2c7bb6") +
  geom_abline(slope = 1, intercept = 0, linetype = "dashed", color = "#d7191c", linewidth = 0.9) +
  theme_minimal(base_size = 11) +
  labs(
    title = "BMA Predictions vs. Single Best BIC Model Predictions",
    x = "Single Best BIC Predicted Strength (MPa)",
    y = "BMA Predicted Strength (MPa)"
  )
ggsave(file.path("output", "figures", "fig5_bma_vs_bestbic_scatter.png"),
       plot = fig5, width = 7, height = 5, dpi = 300, bg = "white")

# ------------------------------------------------------------------------------
# PART 5: Cross-Validation & Predictive Model Comparison (Table 13, Figure 6)
# ------------------------------------------------------------------------------
lead_ids <- unique(c(
  occam_models$Model_ID,
  best_aic$Model_ID,
  best_aicc$Model_ID,
  best_cp$Model_ID,
  best_adjr2$Model_ID,
  all_models$Model_ID[all_models$Size_k == 8]
))

lead_models <- all_models %>%
  filter(Model_ID %in% lead_ids) %>%
  arrange(BIC)

# Deterministic 10-fold partition strictly on the training subsample
set.seed(1205)
K_folds <- 10
fold_id <- sample(rep(seq_len(K_folds), length.out = n_train))

cv_results <- vector("list", nrow(lead_models))

for (i in seq_len(nrow(lead_models))) {
  form_i <- as.formula(lead_models$Formula[i])
  fit_i  <- lm(form_i, data = train_data)
  
  # Exact LOOCV via PRESS
  e_i       <- residuals(fit_i)
  h_i       <- hatvalues(fit_i)
  press_i   <- sum((e_i / (1 - h_i))^2)
  loocv_mse <- press_i / n_train
  
  # Generalized Cross-Validation (GCV)
  p_i   <- lead_models$Size_k[i] + 1
  rss_i <- sum(e_i^2)
  gcv_i <- (rss_i / n_train) / (1 - p_i / n_train)^2
  
  # 10-Fold Cross-Validation
  fold_sq_err <- numeric(n_train)
  for (f in seq_len(K_folds)) {
    tr_f    <- train_data[fold_id != f, ]
    te_f    <- train_data[fold_id == f, ]
    fit_f   <- lm(form_i, data = tr_f)
    preds_f <- predict(fit_f, newdata = te_f)
    fold_sq_err[fold_id == f] <- (te_f$Strength - preds_f)^2
  }
  cv10_mse <- mean(fold_sq_err)
  
  cv_results[[i]] <- data.frame(
    k          = lead_models$Size_k[i],
    Predictors = lead_models$Pred_Short[i],
    BIC        = lead_models$BIC[i],
    PRESS_n    = loocv_mse,
    LOOCV_RMSE = sqrt(loocv_mse),
    CV10_MSE   = cv10_mse,
    GCV        = gcv_i,
    stringsAsFactors = FALSE
  )
}

cv_table <- bind_rows(cv_results) %>%
  arrange(PRESS_n) %>%
  as.data.frame()

write.csv(cv_table, file.path("output", "tables", "table13_cv_model_comparison.csv"), row.names = FALSE)
save_table_png(cv_table, file.path("output", "tables", "table13_cv_model_comparison.png"),
               title = "Table 13: Predictive Performance of Leading Candidate Models (Training Subsample)")

# Figure 6: Comparison of LOOCV (PRESS/n), 10-Fold CV MSE, and GCV
cv_long <- cv_table %>%
  mutate(Model_Label = make.unique(paste0("k=", k, " (BIC=", round(BIC, 1), ")"))) %>%
  select(Model_Label, LOOCV_MSE = PRESS_n, CV10_MSE, GCV) %>%
  pivot_longer(-Model_Label, names_to = "Metric", values_to = "Error")

fig6 <- ggplot(cv_long, aes(x = reorder(Model_Label, Error), y = Error, color = Metric, group = Metric)) +
  geom_point(size = 3) +
  geom_line(linewidth = 0.8) +
  coord_flip() +
  theme_minimal(base_size = 11) +
  labs(
    title = "Cross-Validation and GCV Prediction Error Across Leading Models",
    x = "Candidate Model",
    y = "Estimated Prediction MSE"
  )
ggsave(file.path("output", "figures", "fig6_cv_comparison.png"),
       plot = fig6, width = 8, height = 4.8, dpi = 300, bg = "white")

# ------------------------------------------------------------------------------
# PART 6: Sample-Splitting Model Validation & Diagnostics (Tables 14-17, Figure 7)
# ------------------------------------------------------------------------------

# Lock the selected minimum-BIC specification strictly from the training subsample
locked_formula <- as.formula(best_bic$Formula)
cat("Locked Model Formula:", best_bic$Formula, "\n")

# Refit locked specification once on the untouched validation subsample (n_val = 515)
val_model <- lm(locked_formula, data = val_data)
val_sum   <- summary(val_model)
val_coef  <- coef(val_sum)
val_ci    <- confint(val_model, level = 0.95)
f_val     <- val_sum$fstatistic
p_val     <- pf(f_val[1], f_val[2], f_val[3], lower.tail = FALSE)

# Table 14: Confirmatory OLS Results for the Locked Model on the Validation Subsample
val_table <- data.frame(
  Term       = rownames(val_coef),
  Estimate   = round(val_coef[, 1], 4),
  Std_Error  = round(val_coef[, 2], 4),
  CI_95_Low  = round(val_ci[, 1], 4),
  CI_95_High = round(val_ci[, 2], 4),
  t_value    = round(val_coef[, 3], 3),
  p_value    = fmt_p(val_coef[, 4]),
  row.names  = NULL
)

write.csv(val_table, file.path("output", "tables", "table14_validation_coefficients.csv"), row.names = FALSE)
save_table_png(val_table, file.path("output", "tables", "table14_validation_coefficients.png"),
               title = "Table 14: Confirmatory OLS Results on the Validation Subsample (n = 515)")

# Table 15: Overall Fit Summary of the Locked Model on the Validation Subsample
val_fit_tbl <- data.frame(
  Metric = c(
    "Validation Multiple R-squared",
    "Validation Adjusted R-squared",
    "Validation Residual Standard Error (MPa)",
    "Validation Overall F-statistic",
    "Validation Overall F p-value"
  ),
  Value = c(
    sprintf("%.4f", val_sum$r.squared),
    sprintf("%.4f", val_sum$adj.r.squared),
    sprintf("%.4f", val_sum$sigma),
    sprintf("%.2f (df1 = %d, df2 = %d)", f_val[1], f_val[2], f_val[3]),
    fmt_p(p_val)
  )
)

write.csv(val_fit_tbl, file.path("output", "tables", "table15_validation_fit.csv"), row.names = FALSE)
save_table_png(val_fit_tbl, file.path("output", "tables", "table15_validation_fit.png"),
               title = "Table 15: Overall Fit Summary of the Locked Model on the Validation Subsample")

# Table 16: Parameter Stability Between Training and Validation Subsamples
train_locked_fit <- lm(locked_formula, data = train_data)
tr_coef          <- coef(summary(train_locked_fit))

comp_df <- data.frame(
  Term       = rownames(tr_coef),
  Train_Est  = round(tr_coef[, 1], 4),
  Train_SE   = round(tr_coef[, 2], 4),
  Val_Est    = round(val_coef[, 1], 4),
  Val_SE     = round(val_coef[, 2], 4),
  Difference = round(val_coef[, 1] - tr_coef[, 1], 4),
  Val_p      = fmt_p(val_coef[, 4]),
  row.names  = NULL
)

write.csv(comp_df, file.path("output", "tables", "table16_parameter_stability.csv"), row.names = FALSE)
save_table_png(comp_df, file.path("output", "tables", "table16_parameter_stability.png"),
               title = "Table 16: Stability of Coefficient Estimates (Training vs. Validation Subsamples)")

# Table 17: Out-of-Sample Predictive Performance on the Reserved Validation Subsample
val_preds <- predict(train_locked_fit, newdata = val_data)
oos_rmse  <- sqrt(mean((val_data$Strength - val_preds)^2))
oos_mae   <- mean(abs(val_data$Strength - val_preds))
oos_r2    <- 1 - sum((val_data$Strength - val_preds)^2) /
  sum((val_data$Strength - mean(val_data$Strength))^2)

oos_tbl <- data.frame(
  Metric = c(
    "Out-of-Sample Validation RMSE (MPa)",
    "Out-of-Sample Validation MAE (MPa)",
    "Out-of-Sample Validation R-squared"
  ),
  Value = c(
    sprintf("%.4f", oos_rmse),
    sprintf("%.4f", oos_mae),
    sprintf("%.4f", oos_r2)
  )
)

write.csv(oos_tbl, file.path("output", "tables", "table17_out_of_sample_accuracy.csv"), row.names = FALSE)
save_table_png(oos_tbl, file.path("output", "tables", "table17_out_of_sample_accuracy.png"),
               title = "Table 17: Out-of-Sample Predictive Performance on the Validation Subsample")

# Figure 7: 3-Panel Validation Diagnostics
png(file.path("output", "figures", "fig7_validation_diagnostics.png"), width = 2250, height = 900, res = 220)
par(mfrow = c(1, 3), mar = c(4.2, 4.2, 2.8, 1.0))

# Panel 1: Observed vs. Predicted (Out-of-sample)
plot(
  val_preds, val_data$Strength,
  pch = 19, cex = 0.7, col = adjustcolor("#2c7bb6", alpha.f = 0.55),
  xlab = "Predicted Strength (MPa)",
  ylab = "Observed Strength (MPa)",
  main = "Observed vs. Predicted"
)
abline(0, 1, col = "#d7191c", lwd = 2, lty = 2)

# Panel 2: Residuals vs. Fitted with LOESS smoother
val_fit_vals <- fitted(val_model)
val_resids   <- residuals(val_model)
plot(
  val_fit_vals, val_resids,
  pch = 19, cex = 0.7, col = adjustcolor("#2c7bb6", alpha.f = 0.55),
  xlab = "Fitted Values (MPa)",
  ylab = "Residuals (MPa)",
  main = "Residuals vs. Fitted"
)
abline(h = 0, col = "#d7191c", lwd = 1.5, lty = 2)
lines(lowess(val_fit_vals, val_resids), col = "#1b9e77", lwd = 2)

# Panel 3: Normal Q-Q plot
qqnorm(
  val_resids,
  pch = 19, cex = 0.7, col = adjustcolor("#2c7bb6", alpha.f = 0.55),
  main = "Normal Q-Q Plot"
)
qqline(val_resids, col = "#d7191c", lwd = 1.8)

dev.off()

cat("\n--------------------------------------------------------------------\n")
cat("SUCCESS: Dataset (data/Concrete_Compressive_Strength_Dataset.xlsx),\n")
cat("17 tables (CSV + PNG), 256-model CSV, and 7 figures exported to:\n")
cat(normalizePath(getwd(), winslash = "/"), "\n")
cat("--------------------------------------------------------------------\n")