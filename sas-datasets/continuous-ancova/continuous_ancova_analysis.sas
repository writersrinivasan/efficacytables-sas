/*******************************************************************************
* Program: continuous_ancova_analysis.sas
* Purpose: ANCOVA analysis for continuous efficacy endpoints
* Author: Efficacy Tables Web App Development Team
* Date: 2025-11-26
* 
* Description:
* This program performs ANCOVA (Analysis of Covariance) for continuous efficacy
* endpoints. The analysis adjusts for baseline value and study site, providing
* least square means estimates and treatment comparisons. The program uses
* PROC MIXED for the analysis to handle missing data under MAR assumptions.
*
* Input Dataset: continuous_efficacy
* Output: LSMEANS estimates and treatment comparisons
*******************************************************************************/

/* Define library for input data */
libname inlib "/Users/srinivasanramanujam/Documents/AgenticAI/efficacyTables/sas-datasets/continuous-ancova";

/* ANCOVA Analysis Macro */
%macro continuous_ancova_table(
   data=,           /* Input dataset */
   trt_var=,        /* Treatment variable */ 
   trt_ref=,        /* Reference treatment value */
   outcome_var=,    /* Outcome variable (change from baseline) */
   baseline_var=,   /* Baseline variable for ANCOVA */
   visit_var=,      /* Visit variable */
   pop_flag=,       /* Population flag variable */
   covariates=,     /* Additional covariates (space-delimited) */
   alpha=0.05,      /* Alpha level for confidence intervals */
   output_data=     /* Output dataset name */
);

   /* Filter to analysis population and post-baseline visits */
   data analysis_data;
      set &data;
      where &pop_flag = 'Y' and &visit_var > 0 and 
            not missing(&outcome_var) and not missing(&baseline_var);
   run;
   
   /* Check for adequate sample size per visit */
   proc freq data=analysis_data;
      tables &visit_var * &trt_var / out=sample_sizes;
   run;
   
   /* ANCOVA using PROC MIXED for each visit */
   proc mixed data=analysis_data method=reml;
      by &visit_var;
      class &trt_var &covariates;
      model &outcome_var = &trt_var &baseline_var &covariates / solution ddfm=kr;
      lsmeans &trt_var / diff=control(&trt_ref) cl alpha=&alpha;
      
      ods output lsmeans=lsmeans_out 
                 diffs=diffs_out
                 solutionf=solution_out
                 fitstatistics=fit_stats;
   run;
   
   /* Calculate descriptive statistics by visit and treatment */
   proc means data=analysis_data noprint;
      by &visit_var &trt_var;
      var &baseline_var &outcome_var;
      output out=descriptive_stats
             n=n_base n_outcome
             mean=mean_base mean_outcome  
             std=std_base std_outcome
             min=min_base min_outcome
             max=max_base max_outcome;
   run;
   
   /* Combine LSMEANS with descriptive statistics */
   proc sql;
      create table combined_results as
      select 
         l.&visit_var,
         l.&trt_var,
         d.n_outcome as n,
         d.mean_base,
         d.std_base,
         d.mean_outcome,
         d.std_outcome,
         l.estimate as lsmean,
         l.stderr as lsmean_se,
         l.lower as lsmean_lower,
         l.upper as lsmean_upper
      from lsmeans_out l
      left join descriptive_stats d
      on l.&visit_var = d.&visit_var and l.&trt_var = d.&trt_var
      order by l.&visit_var, l.&trt_var;
   quit;
   
   /* Process treatment differences */
   data treatment_diffs;
      set diffs_out;
      where not missing(estimate);
      
      diff_estimate = estimate;
      diff_se = stderr; 
      diff_lower = lower;
      diff_upper = upper;
      diff_pvalue = probt;
      
      /* Label the comparison */
      comparison = catx(' vs ', &trt_var, _&trt_var);
      
      keep &visit_var comparison diff_estimate diff_se diff_lower diff_upper diff_pvalue;
   run;
   
   /* Create final results table */
   data &output_data;
      merge combined_results treatment_diffs;
      by &visit_var;
      
      /* Format for presentation */
      format n comma6. 
             mean_base mean_outcome lsmean 8.1
             std_base std_outcome lsmean_se diff_se 8.2
             lsmean_lower lsmean_upper diff_lower diff_upper 8.1
             diff_pvalue pvalue6.4;
             
      label n = "Number of Subjects"
            mean_base = "Baseline Mean"
            std_base = "Baseline SD"  
            mean_outcome = "Observed Mean Change"
            std_outcome = "Observed SD Change"
            lsmean = "LS Mean"
            lsmean_se = "LS Mean SE"
            lsmean_lower = "LS Mean 95% CI Lower"
            lsmean_upper = "LS Mean 95% CI Upper"
            diff_estimate = "Treatment Difference"
            diff_se = "Difference SE"
            diff_lower = "Difference 95% CI Lower"
            diff_upper = "Difference 95% CI Upper"
            diff_pvalue = "p-value";
   run;

%mend continuous_ancova_table;

/* Execute ANCOVA analysis */
%continuous_ancova_table(
   data=inlib.continuous_efficacy,
   trt_var=trt01pn,
   trt_ref=0,
   outcome_var=chg,
   baseline_var=base,
   visit_var=avisitn,
   pop_flag=efffl,
   covariates=site,
   alpha=0.05,
   output_data=work.ancova_results
);

/* Create publication-ready table */
title1 "Table 14.2.2 - Analysis of Change from Baseline in Disease Activity Score";
title2 "ANCOVA with Baseline and Site as Covariates";
title3 " ";

proc report data=work.ancova_results nowd split='|'
           style(report)=[borderwidth=1 bordercolor=black]
           style(header)=[background=lightgray font_weight=bold];
           
   column avisitn trt01p n mean_base mean_outcome lsmean lsmean_se 
          lsmean_lower lsmean_upper diff_estimate diff_pvalue;
   
   define avisitn / "Visit|(Week)" order width=8 format=2.
          style(column)=[just=center cellwidth=0.5in];
   define trt01p / "Treatment Group" width=20 flow
          style(column)=[just=left cellwidth=2in];
   define n / "N" width=6 format=comma6.
          style(column)=[just=center cellwidth=0.4in];
   define mean_base / "Baseline|Mean (SD)" width=12 format=8.1
          style(column)=[just=center cellwidth=0.8in];
   define mean_outcome / "Observed|Change Mean (SD)" width=15 format=8.1  
          style(column)=[just=center cellwidth=1in];
   define lsmean / "LS Mean*|(SE)" width=12 format=8.1
          style(column)=[just=center cellwidth=0.8in];
   define lsmean_se / display noprint;
   define lsmean_lower / "95% CI|Lower" width=10 format=8.1
          style(column)=[just=center cellwidth=0.6in];
   define lsmean_upper / "95% CI|Upper" width=10 format=8.1
          style(column)=[just=center cellwidth=0.6in];
   define diff_estimate / "Difference†" width=10 format=8.1
          style(column)=[just=center cellwidth=0.7in];
   define diff_pvalue / "p-value‡" width=10 format=pvalue6.4
          style(column)=[just=center cellwidth=0.6in];
          
   /* Combine mean and SD in display */
   compute mean_base;
      if not missing(mean_base) and not missing(std_base) then
         mean_base = catx(' ', put(mean_base, 8.1), 
                         cats('(', put(std_base, 8.1), ')'));
   endcomp;
   
   compute mean_outcome;
      if not missing(mean_outcome) and not missing(std_outcome) then  
         mean_outcome = catx(' ', put(mean_outcome, 8.1),
                           cats('(', put(std_outcome, 8.1), ')'));
   endcomp;
   
   compute lsmean;
      if not missing(lsmean) and not missing(lsmean_se) then
         lsmean = catx(' ', put(lsmean, 8.1),
                      cats('(', put(lsmean_se, 8.2), ')'));
   endcomp;
   
   /* Add footnotes */
   compute after _page_;
      line " ";
      line "* Least square means adjusted for baseline value and study site";  
      line "† Treatment difference: Active Drug - Placebo";
      line "‡ F-test from ANCOVA model";
      line "SD = Standard Deviation; SE = Standard Error; CI = Confidence Interval";
      line "Lower scores indicate improvement";
   endcomp;
run;

/* Additional analyses */

/* Model diagnostics */
proc mixed data=work.analysis_data;
   where avisitn = 12; /* Week 12 analysis for diagnostics */
   class trt01pn site;
   model chg = trt01pn base site / solution residual;
   output out=residuals residual=resid predicted=pred;
   title "Model Diagnostics - Week 12 ANCOVA";
run;

/* Check residual assumptions */
proc univariate data=residuals normal;
   var resid;
   histogram resid / normal;
   title "Residual Analysis - Normality Check";
run;

/* Sensitivity analysis: Longitudinal model (MMRM) */
proc mixed data=inlib.continuous_efficacy;
   where efffl = 'Y' and avisitn > 0;
   class usubjid trt01pn avisitn site;
   model chg = trt01pn*avisitn base*avisitn site / ddfm=kr;
   repeated avisitn / subject=usubjid type=un;
   lsmeans trt01pn*avisitn / diff=control(0) slice=avisitn;
   title "Sensitivity Analysis - Mixed Model for Repeated Measures";
run;

/* Export results for web application validation */
proc export data=work.ancova_results
   outfile="/Users/srinivasanramanujam/Documents/AgenticAI/efficacyTables/sas-datasets/continuous-ancova/ancova_results.csv"
   dbms=csv replace;
run;

/* Summary for QC */
proc means data=inlib.continuous_efficacy n nmiss mean std min max;
   where efffl = 'Y';
   class trt01pn avisitn;
   var base chg;
   title "Quality Control - Summary Statistics by Visit";
run;
