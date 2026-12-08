# APM1205 – Linear Models | Formative Assessment 7 (FA7)
## Model Selection, Bayesian Model Averaging, and Validation on Concrete Compressive Strength

**Submitted by:**
- Rachelle Erika D. Borja
- Kristine Arllaine S. Daileg

**Course:** APM1205 – Linear Models (BS Applied Mathematics, Far Eastern University Manila)  
**Date:** December 8, 2026

---

## Project Description

This repository contains the complete, reproducible statistical analysis for **Formative Assessment 7 (FA7)** in **APM1205 – Linear Models**. Using the **Concrete Compressive Strength Dataset** from the UCI Machine Learning Repository, this project evaluates candidate multiple linear regression models to identify an appropriate, parsimonious, and validated linear specification. Specifically, the analysis compares five model selection criteria, performs exhaustive all-subsets regression across all $2^8 = 256$ candidate subsets, quantifies model selection uncertainty via BIC-based Bayesian Model Averaging (BMA), evaluates predictive accuracy using cross-validation, and conducts unbiased confirmatory inference through pre-selection sample-splitting validation.

---

## Dataset Source

- **Dataset:** Concrete Compressive Strength Dataset
- **Repository:** UCI Machine Learning Repository — [https://archive.ics.uci.edu/dataset/165/concrete+compressive+strength](https://archive.ics.uci.edu/dataset/165/concrete+compressive+strength)
- **DOI:** `10.24432/C5PK67`
- **Local Compiled File:** `data/Concrete_Compressive_Strength_Dataset.xlsx` (contains 4 tabs: `Full_Dataset`, `Training_515`, `Validation_515`, and `Variable_Dictionary`)
- **Size & Completeness:** $N = 1,030$ observations, 8 quantitative explanatory variables, 1 continuous response variable, and 0 missing values.

| Variable (Code) | Original UCI Name | Role | Units |
| :--- | :--- | :--- | :--- |
| `Strength` ($Y$) | Concrete compressive strength | Response | MPa |
| `Cement` ($X_1$) | Cement (component 1) | Explanatory | $\text{kg/m}^3$ |
| `Slag` ($X_2$) | Blast Furnace Slag (component 2) | Explanatory | $\text{kg/m}^3$ |
| `FlyAsh` ($X_3$) | Fly Ash (component 3) | Explanatory | $\text{kg/m}^3$ |
| `Water` ($X_4$) | Water (component 4) | Explanatory | $\text{kg/m}^3$ |
| `Superplasticizer` ($X_5$) | Superplasticizer (component 5) | Explanatory | $\text{kg/m}^3$ |
| `CoarseAgg` ($X_6$) | Coarse Aggregate (component 6) | Explanatory | $\text{kg/m}^3$ |
| `FineAgg` ($X_7$) | Fine Aggregate (component 7) | Explanatory | $\text{kg/m}^3$ |
| `Age` ($X_8$) | Age | Explanatory | Days (1–365) |

---

## Methodology

1. **Pre-Selection Sample Split & Initial Specification:** Prior to any model fitting or variable selection, the 1,030 observations are randomly split (`set.seed(1205)`) into two equal, disjoint subsamples: a **Training / Exploratory Subsample** ($n_{\text{train}} = 515$) and an untouched **Validation / Confirmatory Subsample** ($n_{\text{val}} = 515$). All eight explanatory variables are explored via scatterplots (OLS + LOESS) and a Pearson correlation matrix, followed by estimation of the full 8-predictor OLS model on the training subsample.
2. **Comparison of Model Selection Criteria:** All candidate models on the training subsample are evaluated using **Adjusted $R^2$** (maximize), **Mallows' $C_p$** (minimize; check $C_p \approx p$), **AIC** (minimize), **$\text{AIC}_c$** (minimize), and **BIC** (minimize), alongside a critique of selecting variables solely via $R^2$ or individual $p$-values.
3. **Exhaustive All-Subsets Regression & BIC Selection:** All $2^8 = 256$ predictor subsets (including the intercept-only model, $k = 0$) are fitted. Models are ranked by $\text{BIC}$ and $\Delta \text{BIC}_j = \text{BIC}_j - \text{BIC}_{\min}$, identifying the best model at each size $k = 0, \dots, 8$, competing models ($\Delta \text{BIC} \le 2$), and predictor inclusion consistency.
4. **BIC-Based Bayesian Model Averaging (BMA):** Applying symmetric Occam's Window ($\Delta \text{BIC} \le 6$), approximate posterior model weights $p_j = \frac{\exp(-0.5\,\Delta\text{BIC}_j)}{\sum_r \exp(-0.5\,\Delta\text{BIC}_r)}$ are computed to obtain Posterior Inclusion Probabilities (PIPs), unconditional and conditional BMA coefficient estimates, BMA standard errors (combining within- and between-model variance), and model-averaged predictions compared against the single best BIC model.
5. **Cross-Validation & Predictive Comparison (Training Set Only):** Leading candidate models are evaluated strictly on the training subsample using exact **Leave-One-Out Cross-Validation ($\text{PRESS}/n$)**, **10-Fold Cross-Validation** (`set.seed(1205)`), and **Generalized Cross-Validation (GCV)**.
6. **Sample-Splitting Confirmatory Validation:** The minimum-BIC specification is locked strictly from the exploratory training analysis and refitted once on the untouched validation subsample ($n_{\text{val}} = 515$) to obtain unbiased coefficients, standard errors, 95% confidence intervals, hypothesis tests, out-of-sample predictive accuracy, and residual diagnostics.

---

## Summary of Key Results

| Analysis Stage | Key Finding |
| :--- | :--- |
| **Full Model (Training, $n = 515$)** | $R^2 = 0.6482$, Adj. $R^2 = 0.6426$, $F(8, 506) = 116.53$ ($p < 0.0001$), RSE $= 10.1219\text{ MPa}$ |
| **Selection Criteria Winners** | Adj. $R^2$, Mallows' $C_p$, AIC, and $\text{AIC}_c$ favor $k = 8$ (Full); **BIC** favors $k = 5$ (`Cement`, `Slag`, `FlyAsh`, `Water`, `Age`) with $\text{BIC}_{\min} = 3888.634$ |
| **All-Subsets & Occam's Window** | 1 model within $\Delta\text{BIC} \le 2$; 3 models within $\Delta\text{BIC} \le 6$ |
| **BMA Posterior Weights & PIPs** | Posterior weights: $0.7677$ ($k=5$), $0.1352$ ($k=6$, `+Superplasticizer`), $0.0971$ ($k=6$, `+FineAgg`). Core 5 predictors all have $\text{PIP} = 1.0000$; BMA vs. Best BIC prediction correlation $r = 1.0000$ (mean abs. diff $= 0.0995\text{ MPa}$) |
| **Cross-Validation (Training)** | Lowest `PRESS/n` $= 105.464$ (LOOCV RMSE $= 10.270\text{ MPa}$) for $k = 8$, vs. $105.892$ ($10.290\text{ MPa}$) for $k = 5$; 10-Fold CV MSE favors $k = 6$ (`106.003`) and $k = 5$ (`106.028`) over $k = 8$ (`106.148`) |
| **Confirmatory Validation ($n = 515$)** | Locked $k = 5$ model confirmed significant overall ($F(5, 509) = 146.98$, $p < 0.0001$; $R^2 = 0.5908$, Adj. $R^2 = 0.5868$); all 5 predictors significant ($p < 0.0001$); Out-of-Sample RMSE $= 10.9543\text{ MPa}$, MAE $= 8.4023\text{ MPa}$, $R^2_{\text{OOS}} = 0.5580$ |

---

## Repository Structure

```text
.
├── Borja-Daileg_LinearModels_FA7.Rmd     # Complete R Markdown source file
├── Borja-Daileg_LinearModels_FA7.pdf     # Rendered PDF report
├── Borja-Daileg_LinearModels_FA7.html    # Rendered HTML report
├── Borja-Daileg_LinearModels_FA7.R       # Standalone R script exporting all tables & figures
├── data/
│   └── Concrete_Compressive_Strength_Dataset.xlsx  # Compiled 4-sheet UCI dataset
├── output/
│   ├── figures/                          # High-resolution plots (fig1 to fig7 .png)
│   └── tables/                           # Exported tables (table1 to table17 .csv & .png + all 256 models)
└── README.md                             # Project overview, methodology, and reproduction guide
```

---

## Instructions for Reproducing the Results

### Prerequisites
- **R** ($\ge 4.2$) and **RStudio**
- Required R packages: `tidyverse`, `readxl`, `writexl`, `knitr`, `gridExtra`, `grid`
- For PDF knitting: a LaTeX distribution such as **TinyTeX** (`tinytex::install_tinytex()`)

Install required packages in R if not already installed:
```r
install.packages(c("tidyverse", "readxl", "writexl", "knitr", "gridExtra", "grid"))
```

### Dataset Loading Behavior (Offline & Online Compatible)
Both `Borja-Daileg_LinearModels_FA7.Rmd` and `Borja-Daileg_LinearModels_FA7.R` automatically check for `data/Concrete_Compressive_Strength_Dataset.xlsx` first and load it locally if present. If the `data/` folder was not downloaded, both scripts automatically fetch and extract the original dataset directly from the UCI Machine Learning Repository into a temporary folder.

### Option A: Knit the R Markdown Report (`.Rmd` → `.pdf` / `.html`)
1. Clone or download this repository.
2. Open `Borja-Daileg_LinearModels_FA7.Rmd` in **RStudio** (in **Source** mode).
3. Click **Knit → Knit to PDF** (or **Knit to HTML**) to reproduce all statistical outputs, tables, visualizations, and interpretations end-to-end.

### Option B: Run the Standalone R Script (`Borja-Daileg_LinearModels_FA7.R`)
1. Open `Borja-Daileg_LinearModels_FA7.R` in **RStudio**.
2. Click **Source** (or run `source("Borja-Daileg_LinearModels_FA7.R")` in the R Console).
3. All exported tables (Tables 1–17 in `.csv` and `.png`, plus `all_subsets_256_models.csv`) and figures (Figures 1–7 in `.png`) will be saved under `output/tables/` and `output/figures/`.

---

## References

- Yeh, I.-C. (1998). Modeling of strength of high-performance concrete using artificial neural networks. *Cement and Concrete Research*, 28(12), 1797–1808.
- Yeh, I.-C. (1998). *Concrete Compressive Strength* [Dataset]. UCI Machine Learning Repository. [https://doi.org/10.24432/C5PK67](https://doi.org/10.24432/C5PK67).
