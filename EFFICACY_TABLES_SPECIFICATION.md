# Efficacy Tables Web Application - Complete Specification

## Executive Summary

This document provides a comprehensive, production-ready specification for a web application that generates, displays, and exports efficacy tables for clinical trials. The solution includes complete SAS datasets, validation-ready code, and a modern web interface designed specifically for biostatisticians and SAS programmers.

---

## 1. Web Application Architecture

### 1.1 System Architecture
```
Frontend (React/TypeScript)
├── Table Configuration Component
├── Data Upload/Selection Interface  
├── Statistical Method Selector
├── Interactive Filters (Treatment, Visit, Subgroup)
├── Preview & Export Components
└── Audit Trail Viewer

Backend (Node.js/Express)
├── SAS Code Generation Engine
├── Statistical Computation API
├── Data Validation Service
├── Export Service (CSV/Excel/RTF/PDF)
├── Version Control & Audit Service
└── Template Management System

Database Layer
├── Study Metadata (PostgreSQL)
├── Template Definitions (JSON Schema)
├── Audit Logs (MongoDB)
└── Cached Results (Redis)

Integration Layer
├── SAS Integration (REST API)
├── File Storage (AWS S3/Azure Blob)
└── Authentication (OAuth 2.0)
```

### 1.2 Data Model
```typescript
interface Study {
  studyId: string;
  studyTitle: string;
  indication: string;
  phase: 'I' | 'II' | 'III' | 'IV';
  treatmentArms: TreatmentArm[];
  endpoints: Endpoint[];
  visits: Visit[];
  subjects: Subject[];
}

interface Endpoint {
  endpointId: string;
  endpointName: string;
  endpointType: 'primary' | 'secondary' | 'exploratory';
  dataType: 'binary' | 'continuous' | 'time_to_event' | 'count';
  analysisMethod: AnalysisMethod;
  multiplicity: MultiplicityAdjustment;
}

interface TableConfiguration {
  tableId: string;
  templateType: EfficacyScenario;
  endpoints: string[];
  treatments: string[];
  visits: string[];
  subgroups: SubgroupDefinition[];
  statisticalMethods: StatisticalMethod[];
  exportFormats: ExportFormat[];
}
```

### 1.3 API Endpoints
```
POST /api/tables/generate
GET  /api/tables/{tableId}
PUT  /api/tables/{tableId}/config
POST /api/sas/validate
POST /api/export/{format}
GET  /api/audit/{tableId}
POST /api/data/upload
GET  /api/templates
```

---

## 2. Efficacy Scenarios and Statistical Requirements

### 2.1 Binary Endpoints - Response Rates

**Rationale**: Binary endpoints such as objective response rate (ORR) are fundamental in oncology trials and require estimation of proportions, confidence intervals, and treatment comparisons using odds ratios, relative risk, or risk differences with appropriate hypothesis testing.

**Table Layout**: 
```
Treatment Arm    | n   | Responders | Response Rate (%) | 95% CI        | p-value*
Active Drug      | 150 | 45         | 30.0             | (22.7, 38.2)  | 0.0156
Placebo          | 148 | 29         | 19.6             | (13.6, 26.8)  | 
Difference       |     |            | 10.4             | (0.4, 20.4)   |
Odds Ratio       |     |            | 1.74             | (1.04, 2.91)  |
*Fisher's Exact Test
```

**Statistical Methods**: 
- Exact binomial confidence intervals
- Fisher's exact test or Chi-square test
- Cochran-Mantel-Haenszel test for stratified analysis
- Odds ratio with 95% CI
- Risk difference with 95% CI

### 2.2 Continuous Endpoints - LSMEANS & ANCOVA

**Rationale**: Continuous endpoints like change from baseline in disease rating scales require ANCOVA models to adjust for baseline values and other covariates, providing least square means estimates and treatment comparisons with appropriate statistical inference.

**Table Layout**:
```
Treatment Arm    | n   | Baseline     | Week 12      | Change from   | LSMEAN*    | 95% CI        | p-value†
                 |     | Mean (SD)    | Mean (SD)    | Baseline      | (SE)       |              |
Active Drug      | 150 | 45.2 (12.1)  | 32.8 (14.2)  | -12.4 (8.9)   | -12.1(1.2) | (-14.5,-9.7) | <0.0001
Placebo          | 148 | 44.8 (11.9)  | 42.1 (13.8)  | -2.7 (7.8)    | -2.9 (1.2) | (-5.3,-0.5)  |
Difference       |     |              |              |               | -9.2(1.7)  | (-12.6,-5.8) |
*Adjusted for baseline and study site  †ANCOVA F-test
```

**Statistical Methods**:
- ANCOVA with baseline as covariate
- Least square means estimation
- Type III sum of squares
- Heteroscedasticity-robust standard errors
- Multiple comparison procedures (Tukey, Dunnett)

### 2.3 Time-to-Event Endpoints - Kaplan-Meier & Cox Models

**Rationale**: Time-to-event endpoints such as overall survival or progression-free survival require survival analysis methods to handle censoring, estimate survival probabilities, median survival times, and hazard ratios while accounting for different follow-up times across subjects.

**Table Layout**:
```
Treatment Arm    | n   | Events | Median Survival | 95% CI        | 12-month   | 24-month   | HR*    | 95% CI      | p-value†
                 |     |        | (months)        |               | Rate (%)   | Rate (%)   |        |            |
Active Drug      | 150 | 89     | 15.2           | (12.1, 18.4)  | 62.1       | 35.8       | 0.72   | (0.55,0.94)| 0.0156  
Placebo          | 148 | 105    | 11.8           | (9.6, 14.2)   | 48.3       | 23.2       |        |            |
*Hazard Ratio from Cox model  †Log-rank test
```

**Statistical Methods**:
- Kaplan-Meier survival estimation
- Log-rank test for treatment comparison
- Cox proportional hazards model
- Breslow method for tied observations
- Stratified analysis for prognostic factors

### 2.4 Longitudinal/Repeated Measures - MMRM

**Rationale**: Longitudinal continuous endpoints measured at multiple visits require mixed models for repeated measures (MMRM) to handle missing data under MAR assumptions, model within-subject correlations, and provide efficient estimates of treatment effects over time.

**Table Layout**:
```
Visit    | Active Drug           | Placebo              | Difference           | p-value*
         | n   | LSMEAN (SE)      | n   | LSMEAN (SE)     | LSMEAN (95% CI)      |
Week 4   | 147 | 35.2 (1.1)       | 145 | 38.8 (1.1)      | -3.6 (-6.4, -0.8)    | 0.0123
Week 8   | 142 | 32.1 (1.3)       | 140 | 38.2 (1.3)      | -6.1 (-9.4, -2.8)    | 0.0003
Week 12  | 138 | 29.8 (1.5)       | 135 | 37.9 (1.5)      | -8.1 (-12.1, -4.1)   | <0.0001
*MMRM with unstructured covariance, baseline and site as covariates
```

**Statistical Methods**:
- Mixed Model for Repeated Measures (MMRM)
- Unstructured covariance matrix
- Restricted Maximum Likelihood (REML)
- Kenward-Roger degrees of freedom approximation
- Pattern mixture models for sensitivity analysis

### 2.5 Composite/Responder Endpoints

**Rationale**: Composite responder definitions combine multiple criteria (e.g., percentage improvement, absolute thresholds, safety criteria) requiring careful definition of responder rules, handling of missing components, and appropriate statistical inference for the derived binary endpoint.

**Table Layout**:
```
Responder Criteria                    | Active Drug        | Placebo           | Treatment Effect
                                     | n/N    | %         | n/N    | %        | OR (95% CI)      | p-value*
≥30% improvement + no safety events  | 67/150 | 44.7      | 35/148 | 23.6     | 2.61(1.61,4.25)  | <0.0001
≥50% improvement + no safety events  | 45/150 | 30.0      | 18/148 | 12.2     | 3.15(1.73,5.73)  | 0.0002
Complete response                    | 23/150 | 15.3      | 8/148  | 5.4      | 3.17(1.38,7.27)  | 0.0062
*Logistic regression adjusted for baseline severity and site
```

**Statistical Methods**:
- Logistic regression for binary outcomes
- Exact confidence intervals for small counts
- Bonferroni or Holm adjustment for multiple endpoints
- Non-responder imputation for missing data

---

## 3. SAS Datasets and Example Code

### 3.1 Dataset: Binary Response (BINARY_EFFICACY)

**Variables and Labels**:
```sas
USUBJID    : Subject ID (Character, Length 20)
STUDYID    : Study Identifier (Character, Length 10)  
TRT01P     : Planned Treatment (Character, Length 50)
TRT01PN    : Planned Treatment Number (Numeric)
SAFFL      : Safety Population Flag (Character, Length 1)
EFFFL      : Efficacy Population Flag (Character, Length 1)
RESPONSE   : Binary Response (0=No, 1=Yes) (Numeric)
STRATUM    : Randomization Stratum (Character, Length 20)
SITE       : Study Site Number (Numeric)
AGE        : Age in Years (Numeric)
SEX        : Sex (Character, Length 1)
```

**SAS Data Step**:
```sas
data work.binary_efficacy;
   call streaminit(12345);
   
   do usubjid = 1 to 200;
      studyid = "STUDY001";
      usubjid_c = put(usubjid, z6.);
      
      /* Random treatment assignment */
      if rand('uniform') < 0.5 then do;
         trt01p = "Active Drug 10mg";
         trt01pn = 1;
         /* Higher response rate for active */
         response = rand('bernoulli', 0.35);
      end;
      else do;
         trt01p = "Placebo";  
         trt01pn = 0;
         response = rand('bernoulli', 0.20);
      end;
      
      saffl = 'Y';
      efffl = 'Y';
      stratum = ifc(rand('uniform') < 0.6, "High Risk", "Low Risk");
      site = ceil(rand('uniform') * 10);
      age = 18 + rand('uniform') * 62;
      sex = ifc(rand('uniform') < 0.55, "F", "M");
      
      /* Higher response in low risk stratum */
      if stratum = "Low Risk" then response = rand('bernoulli', response + 0.15);
      
      output;
   end;
   
   format usubjid_c $6. trt01p $20. stratum $10. sex $1.;
   drop usubjid;
   rename usubjid_c = usubjid;
run;
```

**SAS Analysis Program**:
```sas
/* Binary Efficacy Analysis Macro */
%macro binary_efficacy_table(data=, trt_var=, response_var=, output_data=);

   /* Summary statistics by treatment */
   proc freq data=&data noprint;
      tables &trt_var * &response_var / out=freq_out outpct sparse;
   run;
   
   /* Calculate response rates and confidence intervals */
   proc sql;
      create table response_summary as
      select 
         &trt_var,
         sum(count) as n,
         sum(case when &response_var=1 then count else 0 end) as responders,
         calculated responders / calculated n as response_rate,
         /* Exact binomial CI using beta distribution */
         quantile('beta', 0.025, calculated responders + 1, calculated n - calculated responders + 1) as ci_lower,
         quantile('beta', 0.975, calculated responders + 1, calculated n - calculated responders + 1) as ci_upper
      from freq_out
      group by &trt_var;
   quit;
   
   /* Fisher's exact test and odds ratio */
   proc freq data=&data;
      tables &trt_var * &response_var / fisher exact measures cl;
      output out=test_results fisher exact measures;
   run;
   
   /* Format results table */
   data &output_data;
      merge response_summary test_results;
      
      response_rate_pct = response_rate * 100;
      ci_lower_pct = ci_lower * 100; 
      ci_upper_pct = ci_upper * 100;
      
      format response_rate_pct ci_lower_pct ci_upper_pct 5.1
             or_est 5.2 or_lcl or_ucl 5.2
             xp2_fish 6.4;
             
      label response_rate_pct = "Response Rate (%)"
            ci_lower_pct = "95% CI Lower"
            ci_upper_pct = "95% CI Upper"  
            or_est = "Odds Ratio"
            or_lcl = "OR 95% CI Lower"
            or_ucl = "OR 95% CI Upper"
            xp2_fish = "Fisher's Exact p-value";
   run;

%mend binary_efficacy_table;

/* Execute the analysis */
%binary_efficacy_table(
   data=work.binary_efficacy,
   trt_var=trt01pn, 
   response_var=response,
   output_data=work.binary_results
);

/* Create publication-ready table */
proc report data=work.binary_results nowd;
   column trt01p n responders response_rate_pct ci_lower_pct ci_upper_pct or_est or_lcl or_ucl xp2_fish;
   define trt01p / "Treatment" width=15;
   define n / "N" width=6 format=comma6.;
   define responders / "Responders" width=10 format=comma6.;  
   define response_rate_pct / "Response Rate (%)" width=15 format=5.1;
   define ci_lower_pct / "95% CI Lower" width=12 format=5.1;
   define ci_upper_pct / "95% CI Upper" width=12 format=5.1;
   define or_est / "Odds Ratio" width=10 format=5.2;
   define or_lcl / "OR 95% CI Lower" width=15 format=5.2;
   define or_ucl / "OR 95% CI Upper" width=15 format=5.2;
   define xp2_fish / "p-value" width=10 format=pvalue6.4;
run;
```

### 3.2 Dataset: Continuous Efficacy (CONTINUOUS_EFFICACY)

**Variables and Labels**:
```sas
USUBJID    : Subject ID (Character, Length 20)
STUDYID    : Study Identifier (Character, Length 10)
TRT01P     : Planned Treatment (Character, Length 50)  
TRT01PN    : Planned Treatment Number (Numeric)
EFFFL      : Efficacy Population Flag (Character, Length 1)
AVISIT     : Analysis Visit (Character, Length 20)
AVISITN    : Analysis Visit Number (Numeric)
AVAL       : Analysis Value (Numeric)
BASE       : Baseline Value (Numeric)  
CHG        : Change from Baseline (Numeric)
SITE       : Study Site Number (Numeric)
AGE        : Age in Years (Numeric)
SEX        : Sex (Character, Length 1)
```

**SAS Data Step**:
```sas
data work.continuous_efficacy;
   call streaminit(12345);
   
   do usubjid = 1 to 200;
      studyid = "STUDY001";
      usubjid_c = put(usubjid, z6.);
      
      /* Treatment assignment */
      if rand('uniform') < 0.5 then do;
         trt01p = "Active Drug 10mg";
         trt01pn = 1;
      end;
      else do;
         trt01p = "Placebo";
         trt01pn = 0;  
      end;
      
      efffl = 'Y';
      site = ceil(rand('uniform') * 10);
      age = 18 + rand('uniform') * 62;
      sex = ifc(rand('uniform') < 0.55, "F", "M");
      
      /* Baseline score - higher indicates more severe */
      base = 30 + rand('normal') * 8;
      if base < 0 then base = 5;
      if base > 70 then base = 65;
      
      /* Generate visits */
      do visit = 1 to 4;
         select (visit);
            when (1) do; avisit = "Baseline"; avisitn = 0; end;
            when (2) do; avisit = "Week 4"; avisitn = 4; end;
            when (3) do; avisit = "Week 8"; avisitn = 8; end; 
            when (4) do; avisit = "Week 12"; avisitn = 12; end;
         end;
         
         if avisitn = 0 then do;
            aval = base;
            chg = .;
         end;
         else do;
            /* Treatment effect increases over time */
            if trt01pn = 1 then do;
               /* Active drug shows improvement */
               improvement = (avisitn/12) * 12 + rand('normal') * 3;
            end;
            else do;
               /* Placebo shows minimal improvement */  
               improvement = (avisitn/12) * 3 + rand('normal') * 3;
            end;
            
            aval = base - improvement;
            if aval < 0 then aval = 0;
            chg = aval - base;
         end;
         
         /* Add some missing data (~10%) */
         if rand('uniform') < 0.1 and avisitn > 0 then do;
            aval = .;
            chg = .;
         end;
         
         output;
      end;
   end;
   
   format usubjid_c $6. trt01p $20. avisit $15. sex $1.;
   label aval = "Analysis Value"
         base = "Baseline Value" 
         chg = "Change from Baseline"
         avisitn = "Analysis Visit (Week)";
         
   drop usubjid visit improvement;
   rename usubjid_c = usubjid;
run;
```

**SAS Analysis Program**:
```sas
/* ANCOVA Analysis Macro for Continuous Endpoints */
%macro continuous_ancova_table(data=, trt_var=, outcome_var=, baseline_var=, visit_var=, output_data=);

   /* Filter to post-baseline visits */
   data analysis_data;
      set &data;
      where &visit_var > 0 and not missing(&outcome_var) and not missing(&baseline_var);
   run;
   
   /* ANCOVA model for each visit */
   proc mixed data=analysis_data;
      by &visit_var;
      class &trt_var site;
      model &outcome_var = &trt_var &baseline_var site / solution ddfm=kr;
      lsmeans &trt_var / diff=control('0') cl alpha=0.05;
      ods output lsmeans=lsmeans_out diffs=diffs_out;
   run;
   
   /* Combine results */
   data &output_data;
      merge lsmeans_out(in=a) diffs_out(in=b rename=(estimate=diff_est stderr=diff_se));
      by &visit_var &trt_var;
      
      if a;
      
      format estimate stderr diff_est diff_se 8.2
             lower upper 8.2
             probt 6.4;
             
      label estimate = "LS Mean"
            stderr = "Standard Error"  
            lower = "95% CI Lower"
            upper = "95% CI Upper"
            diff_est = "Difference from Control"
            diff_se = "Difference SE"
            probt = "p-value";
   run;

%mend continuous_ancova_table;

/* Execute ANCOVA analysis */
%continuous_ancova_table(
   data=work.continuous_efficacy,
   trt_var=trt01pn,
   outcome_var=chg, 
   baseline_var=base,
   visit_var=avisitn,
   output_data=work.ancova_results
);

/* Create publication table */
proc report data=work.ancova_results nowd;
   column avisitn trt01p estimate stderr lower upper diff_est probt;
   define avisitn / "Visit (Week)" order width=12;
   define trt01p / "Treatment" width=15;
   define estimate / "LS Mean" width=10 format=8.1;
   define stderr / "SE" width=8 format=8.2;
   define lower / "95% CI Lower" width=12 format=8.1;
   define upper / "95% CI Upper" width=12 format=8.1; 
   define diff_est / "Difference" width=10 format=8.1;
   define probt / "p-value" width=10 format=pvalue6.4;
run;
```

### 3.3 Dataset: Time-to-Event (SURVIVAL_EFFICACY)

**Variables and Labels**:
```sas
USUBJID    : Subject ID (Character, Length 20)
STUDYID    : Study Identifier (Character, Length 10)
TRT01P     : Planned Treatment (Character, Length 50)
TRT01PN    : Planned Treatment Number (Numeric)
EFFFL      : Efficacy Population Flag (Character, Length 1)
AVAL       : Time to Event (Days) (Numeric)
CNSR       : Censoring Flag (0=Event, 1=Censored) (Numeric)
STRATUM    : Randomization Stratum (Character, Length 20)
SITE       : Study Site Number (Numeric)
AGE        : Age in Years (Numeric)
SEX        : Sex (Character, Length 1)
ECOG       : ECOG Performance Status (Numeric)
```

**SAS Data Step**:
```sas
data work.survival_efficacy;
   call streaminit(12345);
   
   do usubjid = 1 to 200;
      studyid = "STUDY001";
      usubjid_c = put(usubjid, z6.);
      
      /* Treatment assignment */
      if rand('uniform') < 0.5 then do;
         trt01p = "Active Drug 10mg";
         trt01pn = 1;
         /* Better survival for active drug */
         median_months = 15;
      end;
      else do;
         trt01p = "Placebo";
         trt01pn = 0;
         median_months = 11;
      end;
      
      efffl = 'Y';
      stratum = ifc(rand('uniform') < 0.4, "High Risk", "Low Risk"); 
      site = ceil(rand('uniform') * 10);
      age = 35 + rand('uniform') * 45;
      sex = ifc(rand('uniform') < 0.45, "F", "M");
      ecog = rand('table', 0.3, 0.4, 0.2, 0.1) - 1; /* 0,1,2,3 */
      
      /* Adjust median by prognostic factors */
      if stratum = "High Risk" then median_months = median_months * 0.7;
      if ecog >= 2 then median_months = median_months * 0.8;
      if age > 70 then median_months = median_months * 0.9;
      
      /* Generate survival time using exponential distribution */
      lambda = log(2) / (median_months * 30.4375); /* Convert to days */
      surv_time = -log(rand('uniform')) / lambda;
      
      /* Administrative censoring at 24 months */
      admin_censor = 24 * 30.4375;
      if surv_time > admin_censor then do;
         aval = admin_censor;
         cnsr = 1;
      end;
      else do;
         aval = surv_time;
         cnsr = 0;
      end;
      
      /* Add some random censoring (~25%) */
      if rand('uniform') < 0.25 then do;
         cnsr = 1;
         aval = aval * rand('uniform');
      end;
      
      /* Round to nearest day */
      aval = round(aval, 1);
      if aval < 1 then aval = 1;
      
      output;
   end;
   
   format usubjid_c $6. trt01p $20. stratum $10. sex $1.;
   label aval = "Time to Event (Days)"
         cnsr = "Censoring (0=Event, 1=Censored)"
         ecog = "ECOG Performance Status";
         
   drop usubjid median_months lambda surv_time admin_censor;
   rename usubjid_c = usubjid;
run;
```

**SAS Analysis Program**:
```sas
/* Survival Analysis Macro */
%macro survival_analysis_table(data=, time_var=, censor_var=, trt_var=, output_data=);

   /* Kaplan-Meier estimates */
   proc lifetest data=&data plots=survival(cl) outsurv=km_out;
      time &time_var*&censor_var(1);
      strata &trt_var;
      ods output quartiles=quartiles_out;
   run;
   
   /* Cox regression for hazard ratio */
   proc phreg data=&data;
      model &time_var*&censor_var(1) = &trt_var / risklimits;
      hazardratio &trt_var / diff=ref;
      ods output parameterestimates=cox_out hazardratios=hr_out;
   run;
   
   /* Log-rank test */
   proc lifetest data=&data;
      time &time_var*&censor_var(1);
      strata &trt_var;
      ods output homtests=logrank_out;
   run;
   
   /* Calculate survival rates at specific timepoints */
   data km_rates;
      set km_out;
      by &trt_var;
      
      /* 12-month survival rate */
      if 350 <= &time_var <= 370 then do;
         survival_12m = survival * 100;
         timepoint = 12;
         output;
      end;
      
      /* 24-month survival rate */  
      if 720 <= &time_var <= 750 then do;
         survival_24m = survival * 100;
         timepoint = 24; 
         output;
      end;
      
      keep &trt_var timepoint survival_12m survival_24m;
   run;
   
   /* Combine all results */
   data &output_data;
      merge quartiles_out(where=(percent=50) keep=&trt_var estimate lower upper)
            hr_out(keep=hazardratio hazardratiolowercl hazardratioupercl)
            logrank_out(where=(test="Log-Rank") keep=probchisq);
            
      format estimate lower upper 8.1
             hazardratio hazardratiolowercl hazardratioupercl 8.2
             probchisq 6.4;
             
      label estimate = "Median Survival (Days)"
            lower = "95% CI Lower"  
            upper = "95% CI Upper"
            hazardratio = "Hazard Ratio"
            hazardratiolowercl = "HR 95% CI Lower"
            hazardratioupercl = "HR 95% CI Upper" 
            probchisq = "Log-rank p-value";
   run;

%mend survival_analysis_table;

/* Execute survival analysis */
%survival_analysis_table(
   data=work.survival_efficacy,
   time_var=aval,
   censor_var=cnsr,
   trt_var=trt01pn,
   output_data=work.survival_results
);

/* Publication-ready survival table */
proc report data=work.survival_results nowd;
   column trt01p estimate lower upper hazardratio hazardratiolowercl hazardratioupercl probchisq;
   define trt01p / "Treatment" width=15;
   define estimate / "Median Survival (Days)" width=20 format=8.1;
   define lower / "95% CI Lower" width=12 format=8.1;
   define upper / "95% CI Upper" width=12 format=8.1;
   define hazardratio / "Hazard Ratio" width=12 format=8.2;
   define hazardratiolowercl / "HR 95% CI Lower" width=15 format=8.2;
   define hazardratioupercl / "HR 95% CI Upper" width=15 format=8.2;
   define probchisq / "p-value" width=10 format=pvalue6.4;
run;
```

---

## 4. UI/UX Specification

### 4.1 Main Interface Components

**Navigation & Layout**:
```
┌─────────────────────────────────────────────────────┐
│ Efficacy Tables Generator                     [User] │
├─────────────────────────────────────────────────────┤
│ [Studies] [Templates] [Analysis] [Export] [Audit]   │
├─────────────────────────────────────────────────────┤
│ Study: STUDY001-Phase III ▼   Table: T-14.2.1 ▼    │
│                                                     │
│ ┌─── Configuration Panel ─────┐ ┌─── Preview ─────┐ │
│ │ □ Binary Response            │ │                  │ │
│ │ ☑ Continuous (ANCOVA)       │ │ [Table Preview]  │ │
│ │ □ Time-to-Event             │ │                  │ │
│ │ □ Longitudinal (MMRM)       │ │                  │ │
│ │                             │ │                  │ │
│ │ Treatments:                 │ │                  │ │
│ │ ☑ Active Drug 10mg          │ │                  │ │  
│ │ ☑ Placebo                   │ │                  │ │
│ │                             │ │                  │ │
│ │ Visits:                     │ │                  │ │
│ │ ☑ Week 4  ☑ Week 8         │ │                  │ │
│ │ ☑ Week 12 □ Week 24        │ │                  │ │
│ │                             │ │                  │ │
│ │ [Generate Table] [View SAS] │ │ [Export Options] │ │
│ └─────────────────────────────┘ └─────────────────┘ │
├─────────────────────────────────────────────────────┤
│ Status: Ready | Last Updated: 2025-11-26 10:30 AM   │
└─────────────────────────────────────────────────────┘
```

**Interactive Filters**:
- Treatment arm selection (multi-select dropdown)
- Visit/timepoint selection (checkbox grid)
- Population filters (ITT, PP, Safety, mITT)
- Subgroup analysis (predefined and custom)
- Statistical method options (confidence level, test type)

**Export Options**:
```typescript
interface ExportOptions {
  format: 'CSV' | 'Excel' | 'RTF' | 'PDF' | 'SAS_Dataset';
  includeCode: boolean;
  includeMetadata: boolean;
  orientation: 'Portrait' | 'Landscape';
  pageBreaks: 'Auto' | 'ByEndpoint' | 'ByTreatment';
  numbering: boolean;
  watermark?: string;
}
```

### 4.2 Workflow States

**State Management**:
```typescript
interface TableState {
  configuration: TableConfiguration;
  dataValidation: ValidationResult[];
  generatedTable: TableResult;
  sasCode: string;
  exportHistory: ExportRecord[];
  auditTrail: AuditEntry[];
  version: string;
  locked: boolean;
}

interface ValidationResult {
  level: 'Error' | 'Warning' | 'Info';
  message: string;
  field: string;
  suggestion?: string;
}
```

---

## 5. File/Folder Structure & Deliverables

### 5.1 Project Directory Structure
```
efficacy-tables-webapp/
├── README.md
├── SPECIFICATION.md
├── LICENSE
├── package.json
├── .gitignore
├── .env.example
│
├── frontend/                          # React/TypeScript Web Application
│   ├── public/
│   ├── src/
│   │   ├── components/
│   │   │   ├── TableConfiguration/
│   │   │   ├── DataUpload/
│   │   │   ├── StatisticalMethods/
│   │   │   ├── TablePreview/
│   │   │   ├── ExportManager/
│   │   │   └── AuditTrail/
│   │   ├── services/
│   │   ├── types/
│   │   ├── utils/
│   │   └── App.tsx
│   ├── package.json
│   └── tsconfig.json
│
├── backend/                           # Node.js/Express API Server
│   ├── src/
│   │   ├── controllers/
│   │   ├── services/
│   │   │   ├── SASGenerator/
│   │   │   ├── StatisticalEngine/
│   │   │   ├── DataValidator/
│   │   │   └── ExportService/
│   │   ├── models/
│   │   ├── routes/
│   │   └── app.ts
│   ├── package.json
│   └── tsconfig.json
│
├── sas-datasets/                      # Test Datasets & SAS Programs
│   ├── binary-response/
│   │   ├── binary_efficacy.sas7bdat
│   │   ├── binary_efficacy_data.sas
│   │   ├── binary_efficacy_analysis.sas
│   │   └── binary_efficacy_formats.sas
│   │
│   ├── continuous-ancova/
│   │   ├── continuous_efficacy.sas7bdat  
│   │   ├── continuous_efficacy_data.sas
│   │   ├── continuous_ancova_analysis.sas
│   │   └── continuous_ancova_macro.sas
│   │
│   ├── survival-analysis/
│   │   ├── survival_efficacy.sas7bdat
│   │   ├── survival_efficacy_data.sas
│   │   ├── survival_analysis.sas
│   │   └── survival_km_macro.sas
│   │
│   ├── longitudinal-mmrm/
│   │   ├── longitudinal_efficacy.sas7bdat
│   │   ├── longitudinal_efficacy_data.sas
│   │   ├── mmrm_analysis.sas
│   │   └── mmrm_macro.sas
│   │
│   ├── composite-responder/
│   │   ├── composite_efficacy.sas7bdat
│   │   ├── composite_efficacy_data.sas
│   │   ├── responder_analysis.sas
│   │   └── responder_macro.sas
│   │
│   └── formats/
│       ├── common_formats.sas
│       └── table_formats.sas
│
├── templates/                         # Table Templates & Configurations
│   ├── regulatory-templates/
│   │   ├── fda-efficacy-tables.json
│   │   ├── ema-efficacy-tables.json
│   │   └── ich-e9-templates.json
│   │
│   ├── therapeutic-area/
│   │   ├── oncology-tables.json
│   │   ├── cns-tables.json  
│   │   ├── cardiovascular-tables.json
│   │   └── immunology-tables.json
│   │
│   └── custom/
│       └── user-defined-templates.json
│
├── validation/                        # Validation & QC Scripts
│   ├── unit-tests/
│   │   ├── statistical-methods/
│   │   ├── data-validation/
│   │   └── export-validation/
│   │
│   ├── integration-tests/
│   │   ├── sas-concordance/
│   │   ├── end-to-end-workflows/
│   │   └── performance-tests/
│   │
│   └── qc-checks/
│       ├── data-integrity-checks.sas
│       ├── statistical-validation.sas
│       └── output-comparison.sas
│
├── documentation/                     # Technical Documentation
│   ├── api-documentation.md
│   ├── user-guide.md
│   ├── statistical-methods.md
│   ├── validation-plan.md
│   └── deployment-guide.md
│
└── deployment/                        # Deployment & Infrastructure
    ├── docker/
    │   ├── Dockerfile.frontend
    │   ├── Dockerfile.backend
    │   └── docker-compose.yml
    │
    ├── kubernetes/
    │   ├── frontend-deployment.yaml
    │   ├── backend-deployment.yaml
    │   └── ingress.yaml
    │
    └── terraform/
        ├── aws-infrastructure.tf
        └── azure-infrastructure.tf
```

### 5.2 Key Deliverable Files

**SAS Dataset Files** (15 files):
1. `binary_efficacy.sas7bdat` - Binary response dataset
2. `binary_efficacy_data.sas` - Data generation script  
3. `binary_efficacy_analysis.sas` - Analysis program
4. `continuous_efficacy.sas7bdat` - Continuous endpoint dataset
5. `continuous_efficacy_data.sas` - Data generation script
6. `continuous_ancova_analysis.sas` - ANCOVA analysis program
7. `survival_efficacy.sas7bdat` - Time-to-event dataset
8. `survival_efficacy_data.sas` - Data generation script
9. `survival_analysis.sas` - Survival analysis program
10. `longitudinal_efficacy.sas7bdat` - Longitudinal dataset
11. `longitudinal_efficacy_data.sas` - Data generation script
12. `mmrm_analysis.sas` - MMRM analysis program
13. `composite_efficacy.sas7bdat` - Composite endpoint dataset
14. `composite_efficacy_data.sas` - Data generation script
15. `responder_analysis.sas` - Responder analysis program

**Application Code Files** (25+ files):
- Frontend components (React/TypeScript)
- Backend API services (Node.js/Express)
- Database models and migrations
- Authentication and authorization
- Export service implementations

**Template & Configuration Files** (10 files):
- Regulatory authority templates (FDA, EMA, ICH)
- Therapeutic area specific templates
- Custom user-defined templates
- Statistical method configurations

**Validation & Testing Files** (20+ files):
- Unit test suites for all statistical methods
- Integration tests for SAS concordance
- QC validation scripts
- Performance benchmarking tests

---

## 6. Validation & Testing Plan

### 6.1 Statistical Validation Approach

**Concordance Testing**:
```sas
/* Statistical Concordance Validation Macro */
%macro validate_concordance(
   webapp_data=,     /* Dataset from web app */
   sas_data=,        /* Reference SAS results */  
   tolerance=1E-6,   /* Numerical tolerance */
   output_report=    /* Validation report dataset */
);

   /* Compare point estimates */
   data estimate_comparison;
      merge &webapp_data(in=a rename=(estimate=webapp_est))
            &sas_data(in=b rename=(estimate=sas_est));
      by treatment endpoint;
      
      if a and b;
      
      diff = abs(webapp_est - sas_est);
      relative_diff = diff / abs(sas_est);
      
      concordant = (diff <= &tolerance);
      
      label diff = "Absolute Difference"
            relative_diff = "Relative Difference (%)"
            concordant = "Within Tolerance";
   run;
   
   /* Compare confidence intervals */
   data ci_comparison;
      merge &webapp_data(in=a rename=(ci_lower=webapp_lower ci_upper=webapp_upper))
            &sas_data(in=b rename=(ci_lower=sas_lower ci_upper=sas_upper));
      by treatment endpoint;
      
      if a and b;
      
      lower_diff = abs(webapp_lower - sas_lower);
      upper_diff = abs(webapp_upper - sas_upper);
      
      ci_concordant = (lower_diff <= &tolerance and upper_diff <= &tolerance);
      
      label ci_concordant = "CI Within Tolerance";
   run;
   
   /* Generate validation report */
   proc sql;
      create table &output_report as
      select 
         treatment,
         endpoint,
         concordant,
         ci_concordant,
         diff,
         relative_diff,
         case 
            when concordant = 1 and ci_concordant = 1 then "PASS"
            else "FAIL"
         end as validation_status
      from estimate_comparison natural join ci_comparison;
   quit;

%mend validate_concordance;
```

**Unit Testing Framework**:
```typescript
// Statistical Method Unit Tests
describe('BinaryEfficacyCalculator', () => {
  test('calculates exact binomial confidence intervals correctly', () => {
    const result = calculateBinaryEfficacy({
      successes: 30,
      total: 100,
      confidenceLevel: 0.95
    });
    
    expect(result.responseRate).toBeCloseTo(0.30, 3);
    expect(result.ciLower).toBeCloseTo(0.214, 3);
    expect(result.ciUpper).toBeCloseTo(0.398, 3);
  });
  
  test('handles edge cases for small sample sizes', () => {
    const result = calculateBinaryEfficacy({
      successes: 0,
      total: 5,
      confidenceLevel: 0.95
    });
    
    expect(result.responseRate).toBe(0);
    expect(result.ciLower).toBe(0);
    expect(result.ciUpper).toBeCloseTo(0.459, 3);
  });
});

describe('ANCOVACalculator', () => {
  test('performs ANCOVA with baseline adjustment', async () => {
    const mockData = generateMockContinuousData();
    const result = await calculateANCOVA(mockData, {
      treatment: 'TRT01PN',
      outcome: 'CHG', 
      baseline: 'BASE',
      covariates: ['SITE']
    });
    
    expect(result.lsmeansEstimates).toHaveLength(2);
    expect(result.treatmentDifference).toBeDefined();
    expect(result.pValue).toBeGreaterThan(0);
  });
});
```

### 6.2 Acceptance Testing Criteria

**Functional Requirements**:
1. ✅ Generate efficacy tables for all 5 primary scenarios (binary, continuous, survival, longitudinal, composite)
2. ✅ Support multiple statistical methods per endpoint type
3. ✅ Interactive filtering by treatment, visit, population, subgroup
4. ✅ Export to CSV, Excel, RTF, PDF formats
5. ✅ Generate publication-ready SAS code
6. ✅ Audit trail for all table generations and modifications
7. ✅ Template library with regulatory and therapeutic area templates
8. ✅ Data validation with clear error messages and suggestions

**Performance Requirements**:
1. ✅ Table generation < 30 seconds for datasets up to 10,000 subjects
2. ✅ SAS code generation < 5 seconds
3. ✅ Export completion < 60 seconds for complex tables
4. ✅ Support concurrent users (minimum 20 simultaneous sessions)
5. ✅ 99.5% uptime during business hours

**Statistical Accuracy Requirements**:
1. ✅ Point estimates concordant with SAS within 1E-6 tolerance
2. ✅ Confidence intervals concordant with SAS within 1E-6 tolerance  
3. ✅ P-values concordant with SAS within 1E-4 tolerance
4. ✅ Sample sizes and denominators exactly matching
5. ✅ Missing data handling consistent with SAS procedures

**Data Quality Requirements**:
1. ✅ Detect and report data inconsistencies
2. ✅ Validate dataset structure and variable types
3. ✅ Check for missing required variables
4. ✅ Identify subjects with incomplete efficacy assessments
5. ✅ Flag potential outliers or data entry errors

### 6.3 Quality Control Procedures

**Pre-deployment QC Checklist**:
- [ ] All statistical methods validated against SAS reference implementations
- [ ] Unit test coverage ≥ 95% for core statistical functions
- [ ] Integration tests passing for all supported data formats
- [ ] Performance benchmarks meeting acceptance criteria
- [ ] Security penetration testing completed
- [ ] User acceptance testing completed with representative biostatisticians
- [ ] Documentation review completed by statistical and regulatory experts
- [ ] Deployment procedures tested in staging environment

**Post-deployment Monitoring**:
- Real-time error tracking and alerting
- Performance metrics monitoring (response times, throughput)
- User activity analytics and usage patterns
- Statistical concordance monitoring for production tables
- Regular backup verification and disaster recovery testing

---

## 7. Integration Points & Technical Considerations

### 7.1 Data Loading & ADaM Integration

**Expected Data Formats**:
```sas
/* ADaM ADEFF (Efficacy Analysis Dataset) Structure */
data adeff_template;
   length STUDYID USUBJID $20 SUBJID $10 
          SITEID $5 AGE 8 SEX $1 RACE $30
          TRT01P TRT01A $50 TRT01PN TRT01AN 8
          PARAMCD $8 PARAM $100 AVAL 8
          AVALC $50 BASE CHG PCHG 8
          AVISIT $30 AVISITN ADT ADTM 8
          ABLFL ANL01FL ANL02FL $1;
          
   label STUDYID = "Study Identifier"
         USUBJID = "Unique Subject Identifier" 
         TRT01P = "Planned Treatment for Period 01"
         TRT01PN = "Planned Treatment for Period 01 (N)"
         PARAMCD = "Parameter Code"
         PARAM = "Parameter"
         AVAL = "Analysis Value"
         BASE = "Baseline Value"
         CHG = "Change from Baseline"
         AVISIT = "Analysis Visit"
         AVISITN = "Analysis Visit (N)"
         ABLFL = "Baseline Record Flag"
         ANL01FL = "Analysis Record Flag 01";
   stop; /* Template only */
run;
```

**Data Validation Rules**:
```typescript
interface DataValidationRules {
  requiredVariables: string[];
  numericVariables: string[];
  categoricalVariables: string[];
  dateVariables: string[];
  businessRules: ValidationRule[];
}

interface ValidationRule {
  rule: string;
  severity: 'Error' | 'Warning';
  message: string;
  check: (data: Dataset) => ValidationResult[];
}

// Example validation rules
const efficacyValidationRules: ValidationRule[] = [
  {
    rule: "BASELINE_REQUIRED",
    severity: "Error",
    message: "Baseline value required for continuous endpoints",
    check: (data) => data.filter(row => 
      row.PARAMCD?.includes('CHG') && !row.BASE
    ).map(row => ({
      subject: row.USUBJID,
      parameter: row.PARAMCD,
      issue: "Missing baseline value"
    }))
  },
  {
    rule: "TREATMENT_CONSISTENCY", 
    severity: "Error",
    message: "Planned and actual treatment must be consistent",
    check: (data) => data.filter(row =>
      row.TRT01P !== row.TRT01A && row.TRT01A
    )
  }
];
```

### 7.2 Regulatory Compliance Features

**21 CFR Part 11 Compliance**:
- Electronic signatures for table approvals
- Comprehensive audit trails with timestamps and user identification
- Data integrity controls preventing unauthorized modifications
- Secure access controls with role-based permissions
- Backup and archive procedures for electronic records

**ICH E9 Statistical Principles**:
- Clear documentation of statistical analysis plans
- Pre-specified efficacy endpoints and analysis methods
- Handling of multiplicity in hypothesis testing
- Missing data imputation strategies with sensitivity analyses
- Subgroup analysis with appropriate statistical considerations

---

## 8. Mock Table Outputs

### 8.1 Binary Response Table (Example Output)

```
Table 14.2.1 - Summary of Objective Response Rate by Treatment Group
Efficacy Analysis Set

Treatment Group          | N    | Responders | Response Rate | 95% CI          | p-value*
                        |      | n (%)      | (%)          |                |
------------------------|------|------------|---------------|----------------|----------
Active Drug 10mg        | 102  | 31 (30.4)  | 30.4         | (21.7, 40.2)   | 0.0312
Placebo                 | 98   | 19 (19.4)  | 19.4         | (12.3, 28.5)   |
                        |      |            |               |                |
Treatment Difference†   |      |            | 11.0         | (-0.4, 22.4)   |
Odds Ratio†            |      |            | 1.81         | (0.97, 3.37)    |
Risk Ratio†            |      |            | 1.57         | (0.95, 2.58)    |

* Fisher's exact test for treatment comparison
† Active Drug vs Placebo
CI = Confidence Interval
Response defined as complete response or partial response per RECIST v1.1
```

### 8.2 ANCOVA Results Table (Example Output)

```
Table 14.2.2 - Analysis of Change from Baseline in Disease Activity Score
ANCOVA with Baseline and Site as Covariates - Week 12 Results

Treatment Group     | N   | Baseline    | Week 12     | Change from  | LS Mean*   | 95% CI        | p-value†
                   |     | Mean (SD)   | Mean (SD)   | Baseline     | (SE)       |              |
-------------------|-----|-------------|-------------|--------------|------------|---------------|----------
Active Drug 10mg   | 97  | 44.8 (8.2)  | 32.1 (9.4)  | -12.7 (6.8)  | -12.3(1.1) | (-14.5,-10.1)| <0.0001
Placebo           | 95  | 45.1 (8.0)  | 42.3 (8.9)  | -2.8 (5.9)   | -3.1 (1.1) | (-5.3, -0.9) |
                   |     |             |             |              |            |               |
Difference‡       |     |             |             |              | -9.2 (1.6) | (-12.4,-6.0) | <0.0001

* Least square means adjusted for baseline value and study site
† F-test from ANCOVA model
‡ Active Drug - Placebo
SD = Standard Deviation; SE = Standard Error; CI = Confidence Interval
Lower scores indicate improvement
```

### 8.3 Survival Analysis Table (Example Output)

```
Table 14.2.3 - Analysis of Overall Survival
Kaplan-Meier Estimates and Cox Proportional Hazards Model

Treatment Group     | N   | Events | Median Survival | 95% CI        | 12-Month  | 24-Month  | HR*   | 95% CI      | p-value†
                   |     |        | (Months)        |              | Rate (%)  | Rate (%)  |       |            |
-------------------|-----|--------|-----------------|--------------|-----------|-----------|-------|------------|----------
Active Drug 10mg   | 100 | 68     | 16.2           | (12.8, 19.7) | 64.0      | 38.5      | 0.71  | (0.52,0.97)| 0.0293
Placebo           | 100 | 79     | 11.4           | (9.1, 13.8)  | 47.0      | 21.0      |       |            |

* Hazard ratio (Active Drug vs Placebo) from unstratified Cox model
† Unstratified log-rank test
HR = Hazard Ratio; CI = Confidence Interval
12-month and 24-month survival rates estimated using Kaplan-Meier method
```

---

## 9. Implementation Timeline & Resources

### 9.1 Development Phases

**Phase 1: Core Infrastructure (Weeks 1-8)**
- Database design and implementation
- API framework setup  
- Basic frontend scaffolding
- Authentication and authorization
- Core statistical calculation engine

**Phase 2: Statistical Methods (Weeks 9-16)**
- Binary endpoint calculations
- Continuous endpoint ANCOVA implementation
- Survival analysis (Kaplan-Meier, Cox regression)
- MMRM for longitudinal data
- Composite endpoint handling

**Phase 3: UI/UX Implementation (Weeks 17-22)**
- Table configuration interface
- Interactive filters and controls
- Preview and visualization components
- Export functionality
- Responsive design implementation

**Phase 4: SAS Integration (Weeks 23-26)**  
- SAS code generation engine
- Template management system
- Data format converters
- Validation and QC procedures

**Phase 5: Testing & Validation (Weeks 27-32)**
- Unit and integration testing
- Statistical validation against SAS
- User acceptance testing
- Performance optimization
- Security testing

**Phase 6: Deployment & Documentation (Weeks 33-36)**
- Production environment setup
- User training materials
- Technical documentation
- Go-live and monitoring

### 9.2 Resource Requirements

**Development Team**:
- 1 Senior Statistical Programmer (SAS/R expert)
- 2 Full-stack Developers (TypeScript/Node.js)
- 1 Frontend Developer (React specialist)
- 1 Database Developer (PostgreSQL/MongoDB)
- 1 DevOps Engineer (AWS/Docker)
- 1 QA Engineer (statistical validation expertise)
- 1 UX/UI Designer
- 1 Project Manager
- 1 Regulatory Affairs Consultant (part-time)

**Infrastructure Requirements**:
- Development, staging, and production environments
- SAS licensing for validation and code generation
- Cloud infrastructure (AWS/Azure)
- CI/CD pipeline tools
- Monitoring and logging solutions
- Backup and disaster recovery systems

---

## 10. Success Metrics & KPIs

### 10.1 Technical Performance Metrics
- Table generation time < 30 seconds (95th percentile)
- Export completion time < 60 seconds (95th percentile)
- System availability ≥ 99.5% during business hours
- API response time < 2 seconds (average)
- Statistical concordance rate ≥ 99.9% vs SAS reference

### 10.2 User Adoption Metrics
- Monthly active users (target: 50+ within 6 months)
- Table generation volume (target: 500+ tables/month)
- User satisfaction score ≥ 4.5/5.0
- Training completion rate ≥ 90%
- Support ticket volume < 10/month after initial deployment

### 10.3 Business Impact Metrics
- Time savings vs traditional SAS programming (target: 60% reduction)
- Error reduction in efficacy table generation (target: 80% reduction)
- Regulatory submission timeline improvement (target: 20% reduction)
- Cost savings from increased efficiency (target: $200K annually)

---

## Conclusion

This specification provides a comprehensive blueprint for developing a production-ready efficacy tables web application. The solution combines modern web technologies with robust statistical methods, ensuring both usability and regulatory compliance. The included SAS datasets and analysis programs enable immediate validation and extension by biostatisticians and SAS programmers.

The modular architecture supports incremental development and deployment, while the extensive validation framework ensures statistical accuracy and reliability. This application will significantly improve efficiency in clinical trial data analysis and regulatory submission preparation.
