/*******************************************************************************
* Program: mmrm_analysis.sas
* Purpose: Mixed Model for Repeated Measures (MMRM) analysis
* Author: Efficacy Tables Web App Development Team
* Date: 2025-11-26
* 
* Description:
* This program performs MMRM analysis for longitudinal efficacy endpoints.
* The analysis uses PROC MIXED with unstructured covariance matrix to model
* within-subject correlations and handle missing data under MAR assumptions.
* The program provides least square means estimates and treatment comparisons
* at each visit.
*
* Input Dataset: longitudinal_efficacy
* Output: MMRM LSMEANS estimates and treatment comparisons by visit
*******************************************************************************/

/* Define library for input data */
libname inlib "/Users/srinivasanramanujam/Documents/AgenticAI/efficacyTables/sas-datasets/longitudinal-mmrm";

/* MMRM Analysis Macro */
%macro mmrm_analysis_table(
   data=,           /* Input dataset */
   subject_var=,    /* Subject identifier */
   trt_var=,        /* Treatment variable */ 
   trt_ref=,        /* Reference treatment value */
   visit_var=,      /* Visit variable */
   outcome_var=,    /* Outcome variable (change from baseline) */
   baseline_var=,   /* Baseline variable for adjustment */
   covariates=,     /* Additional covariates (space-delimited) */
   pop_flag=,       /* Population flag variable */
   covariance=UN,   /* Covariance structure (UN, CS, AR1, etc.) */
   alpha=0.05,      /* Alpha level for confidence intervals */
   output_data=     /* Output dataset name */
);

   /* Filter to analysis population and post-baseline visits */
   data analysis_data;
      set &data;
      where &pop_flag = 'Y' and &visit_var > 0 and not missing(&outcome_var);
   run;
   
   /* Count subjects and observations per visit */
   proc freq data=analysis_data;
      tables &visit_var * &trt_var / out=sample_sizes;
   run;
   
   /* Primary MMRM analysis */
   proc mixed data=analysis_data method=reml;
      class &subject_var &trt_var &visit_var &covariates;
      model &outcome_var = &trt_var*&visit_var &baseline_var*&visit_var &covariates / 
            ddfm=kr solution;
      repeated &visit_var / subject=&subject_var type=&covariance r rcorr;
      lsmeans &trt_var*&visit_var / diff=control(&trt_ref) slice=&visit_var cl alpha=&alpha;
      
      ods output lsmeans=lsmeans_out 
                 diffs=diffs_out
                 solutionf=solution_out
                 fitstatistics=fit_stats
                 covparms=cov_parms
                 rcorr=corr_matrix;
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
   
   /* Create analysis population summary */
   proc sql;
      create table population_summary as
      select 
         &visit_var,
         &trt_var,
         count(*) as n_analyzed,
         count(distinct &subject_var) as n_subjects
      from analysis_data
      group by &visit_var, &trt_var
      order by &visit_var, &trt_var;
   quit;
   
   /* Combine LSMEANS with descriptive statistics */
   proc sql;
      create table combined_results as
      select 
         l.&visit_var,
         l.&trt_var,
         p.n_analyzed as n,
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
      left join population_summary p
      on l.&visit_var = p.&visit_var and l.&trt_var = p.&trt_var
      order by l.&visit_var, l.&trt_var;
   quit;
   
   /* Process treatment differences by visit */
   data treatment_diffs;
      set diffs_out;
      where not missing(estimate) and &visit_var = _&visit_var;
      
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
             
      label n = "Number of Observations"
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

%mend mmrm_analysis_table;

/* Execute MMRM analysis */
%mmrm_analysis_table(
   data=inlib.longitudinal_efficacy,
   subject_var=usubjid,
   trt_var=trt01pn,
   trt_ref=0,
   visit_var=avisitn,
   outcome_var=chg,
   baseline_var=base,
   covariates=site,
   pop_flag=efffl,
   covariance=UN,
   alpha=0.05,
   output_data=work.mmrm_results
);

/* Create publication-ready table */
title1 "Table 14.2.4 - Analysis of Change from Baseline in Pain Score";
title2 "Mixed Model for Repeated Measures (MMRM) with Unstructured Covariance";
title3 " ";

proc report data=work.mmrm_results nowd split='|'
           style(report)=[borderwidth=1 bordercolor=black]
           style(header)=[background=lightgray font_weight=bold];
           
   column avisitn trt01p n mean_outcome lsmean lsmean_se 
          lsmean_lower lsmean_upper diff_estimate diff_pvalue;
   
   define avisitn / "Visit|(Week)" order width=8 format=2.
          style(column)=[just=center cellwidth=0.5in];
   define trt01p / "Treatment Group" width=20 flow
          style(column)=[just=left cellwidth=2in];
   define n / "N" width=6 format=comma6.
          style(column)=[just=center cellwidth=0.4in];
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
      line "* Least square means from MMRM with unstructured covariance matrix";
      line "  Model includes treatment*visit, baseline*visit, and site effects";  
      line "† Treatment difference: Active Drug - Placebo";
      line "‡ F-test from MMRM model with Kenward-Roger degrees of freedom";
      line "SD = Standard Deviation; SE = Standard Error; CI = Confidence Interval";
      line "Negative values indicate improvement (reduced pain)";
   endcomp;
run;

/* Additional analyses */

/* Model fit statistics comparison */
%macro compare_covariance_structures();
   /* Unstructured */
   proc mixed data=work.analysis_data method=reml;
      class usubjid trt01pn avisitn site;
      model chg = trt01pn*avisitn base*avisitn site / ddfm=kr;
      repeated avisitn / subject=usubjid type=un;
      ods output fitstatistics=fit_un;
   run;
   
   /* Compound Symmetry */
   proc mixed data=work.analysis_data method=reml;
      class usubjid trt01pn avisitn site;
      model chg = trt01pn*avisitn base*avisitn site / ddfm=kr;
      repeated avisitn / subject=usubjid type=cs;
      ods output fitstatistics=fit_cs;
   run;
   
   /* AR(1) */
   proc mixed data=work.analysis_data method=reml;
      class usubjid trt01pn avisitn site;
      model chg = trt01pn*avisitn base*avisitn site / ddfm=kr;
      repeated avisitn / subject=usubjid type=ar(1);
      ods output fitstatistics=fit_ar1;
   run;
   
   /* Compare fit statistics */
   data fit_comparison;
      set fit_un(in=a) fit_cs(in=b) fit_ar1(in=c);
      if a then covariance = "Unstructured";
      else if b then covariance = "Compound Symmetry";
      else if c then covariance = "AR(1)";
   run;
   
   proc print data=fit_comparison;
      where descr in ("AIC (Smaller is Better)", "BIC (Smaller is Better)");
      title "Covariance Structure Comparison";
   run;
%mend;

%compare_covariance_structures();

/* Residual analysis */
proc mixed data=work.analysis_data method=reml;
   class usubjid trt01pn avisitn site;
   model chg = trt01pn*avisitn base*avisitn site / ddfm=kr residual;
   repeated avisitn / subject=usubjid type=un;
   output out=residuals residual=resid predicted=pred;
   title "MMRM Model with Residuals";
run;

/* Check residual assumptions */
proc univariate data=residuals normal;
   var resid;
   histogram resid / normal;
   title "Residual Analysis - Normality Check";
run;

/* Plot residuals vs predicted */
proc sgplot data=residuals;
   scatter x=pred y=resid / group=trt01pn;
   refline 0 / axis=y lineattrs=(color=red pattern=dash);
   title "Residuals vs Predicted Values by Treatment";
   xaxis label="Predicted Change from Baseline";
   yaxis label="Residuals";
run;

/* Sensitivity analysis: Pattern Mixture Model */
proc mixed data=inlib.longitudinal_efficacy;
   where efffl = 'Y' and avisitn > 0;
   class usubjid trt01pn avisitn site dropout;
   model chg = trt01pn*avisitn*dropout base*avisitn site / ddfm=kr;
   repeated avisitn / subject=usubjid type=un;
   lsmeans trt01pn*avisitn / diff=control(0) slice=avisitn;
   title "Sensitivity Analysis - Pattern Mixture Model";
   title2 "(Includes Dropout Pattern in Model)";
run;

/* Missing data pattern analysis */
proc freq data=inlib.longitudinal_efficacy;
   where efffl = 'Y';
   tables avisitn * trt01pn * (aval chg) / missing;
   title "Missing Data Pattern Analysis";
run;

/* Calculate completion rates by visit */
proc sql;
   create table completion_rates as
   select 
      avisitn,
      trt01pn,
      count(distinct usubjid) as total_subjects,
      sum(case when not missing(chg) then 1 else 0 end) as completed,
      calculated completed / calculated total_subjects as completion_rate
   from (select distinct usubjid, trt01pn from inlib.longitudinal_efficacy where efffl='Y') a
   cross join (select distinct avisitn from inlib.longitudinal_efficacy where avisitn > 0) b
   left join inlib.longitudinal_efficacy c
   on a.usubjid = c.usubjid and b.avisitn = c.avisitn
   group by avisitn, trt01pn
   order by avisitn, trt01pn;
quit;

proc print data=completion_rates;
   format completion_rate percent8.1;
   title "Visit Completion Rates by Treatment";
run;

/* Export results for web application validation */
proc export data=work.mmrm_results
   outfile="/Users/srinivasanramanujam/Documents/AgenticAI/efficacyTables/sas-datasets/longitudinal-mmrm/mmrm_results.csv"
   dbms=csv replace;
run;

/* Summary for QC */
proc means data=inlib.longitudinal_efficacy n nmiss mean std min max;
   where efffl = 'Y';
   class trt01pn avisitn;
   var base chg;
   title "Quality Control - Summary Statistics by Visit";
run;
