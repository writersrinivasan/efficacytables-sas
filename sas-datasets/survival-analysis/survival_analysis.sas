/*******************************************************************************
* Program: survival_analysis.sas
* Purpose: Time-to-event analysis for survival efficacy endpoints
* Author: Efficacy Tables Web App Development Team
* Date: 2025-11-26
* 
* Description:
* This program performs comprehensive survival analysis including Kaplan-Meier
* estimates, log-rank tests, Cox proportional hazards models, and calculation
* of survival rates at specific timepoints. The analysis provides median
* survival times, hazard ratios, and confidence intervals suitable for
* regulatory submissions.
*
* Input Dataset: survival_efficacy
* Output: Survival summary table with KM estimates and Cox model results
*******************************************************************************/

/* Define library for input data */
libname inlib "/Users/srinivasanramanujam/Documents/AgenticAI/efficacyTables/sas-datasets/survival-analysis";

/* Survival Analysis Macro */
%macro survival_analysis_table(
   data=,           /* Input dataset */
   time_var=,       /* Time variable (days) */
   censor_var=,     /* Censoring variable (0=event, 1=censored) */
   trt_var=,        /* Treatment variable */
   trt_ref=,        /* Reference treatment value */
   strata_var=,     /* Stratification variable (optional) */
   covariates=,     /* Additional covariates for Cox model */
   pop_flag=,       /* Population flag variable */
   alpha=0.05,      /* Alpha level for confidence intervals */
   timepoints=,     /* Timepoints for survival rate estimation (days) */
   output_data=     /* Output dataset name */
);

   /* Filter to analysis population */
   data analysis_data;
      set &data;
      where &pop_flag = 'Y' and not missing(&time_var) and not missing(&censor_var);
   run;
   
   /* Kaplan-Meier analysis with quartiles */
   %if &strata_var = %then %do;
      /* Unstratified analysis */
      proc lifetest data=analysis_data plots=none
                    outsurv=km_curves;
         time &time_var*&censor_var(1);
         strata &trt_var;
         ods output quartiles=km_quartiles homtests=logrank_test;
      run;
   %end;
   %else %do;
      /* Stratified log-rank test */
      proc lifetest data=analysis_data plots=none
                    outsurv=km_curves;
         time &time_var*&censor_var(1);
         strata &trt_var;
         test &strata_var;
         ods output quartiles=km_quartiles homtests=logrank_test;
      run;
   %end;
   
   /* Cox proportional hazards model */
   %if &covariates = %then %do;
      /* Univariate Cox model */
      proc phreg data=analysis_data;
         model &time_var*&censor_var(1) = &trt_var / risklimits;
         hazardratio &trt_var / diff=ref(&trt_ref);
         ods output parameterestimates=cox_params hazardratios=cox_hr;
      run;
   %end;
   %else %do;
      /* Multivariate Cox model with covariates */
      proc phreg data=analysis_data;
         class &covariates;
         model &time_var*&censor_var(1) = &trt_var &covariates / risklimits;
         hazardratio &trt_var / diff=ref(&trt_ref);
         ods output parameterestimates=cox_params hazardratios=cox_hr;
      run;
   %end;
   
   /* Calculate survival rates at specific timepoints */
   %if &timepoints ne %then %do;
      data survival_rates;
         set km_curves;
         by &trt_var;
         
         /* Define timepoints of interest */
         array timepoint_list[*] (&timepoints);
         
         do i = 1 to dim(timepoint_list);
            target_time = timepoint_list[i];
            
            /* Find survival estimate closest to target time */
            if &time_var <= target_time then do;
               time_months = target_time / 30.4375;
               survival_pct = survival * 100;
               sdf_lower_pct = sdf_lower * 100;
               sdf_upper_pct = sdf_upper * 100;
               
               /* Keep the last observation at or before target time */
               retain last_survival last_lower last_upper;
               last_survival = survival_pct;
               last_lower = sdf_lower_pct;
               last_upper = sdf_upper_pct;
            end;
            else if lag(&time_var) <= target_time < &time_var then do;
               /* Use last available estimate */
               time_months = target_time / 30.4375;
               survival_pct = last_survival;
               sdf_lower_pct = last_lower;
               sdf_upper_pct = last_upper;
               output;
            end;
         end;
         
         keep &trt_var time_months survival_pct sdf_lower_pct sdf_upper_pct;
      run;
      
      /* Reshape survival rates */
      proc transpose data=survival_rates out=survival_rates_wide prefix=surv_;
         by &trt_var;
         id time_months;
         var survival_pct;
      run;
   %end;
   
   /* Count events and subjects by treatment */
   proc sql;
      create table event_summary as
      select 
         &trt_var,
         count(*) as total_subjects,
         sum(case when &censor_var = 0 then 1 else 0 end) as events,
         sum(case when &censor_var = 1 then 1 else 0 end) as censored,
         calculated events / calculated total_subjects as event_rate
      from analysis_data
      group by &trt_var
      order by &trt_var;
   quit;
   
   /* Combine all results */
   data &output_data;
      merge event_summary
            km_quartiles(where=(percent=50) keep=&trt_var percent estimate lower upper)
            cox_hr(keep=hazardratio hazardratiolowercl hazardratioupercl)
            logrank_test(where=(test="Log-Rank") keep=probchisq);
            
      /* Convert median survival from days to months */
      median_survival_months = estimate / 30.4375;
      median_lower_months = lower / 30.4375;
      median_upper_months = upper / 30.4375;
      
      /* Format for presentation */
      format total_subjects events censored comma6.
             event_rate percent8.1
             median_survival_months median_lower_months median_upper_months 8.1
             hazardratio hazardratiolowercl hazardratioupercl 8.2
             probchisq pvalue6.4;
             
      label total_subjects = "Number of Subjects"
            events = "Number of Events"
            censored = "Number Censored"
            event_rate = "Event Rate (%)"
            median_survival_months = "Median Survival (Months)"
            median_lower_months = "Median 95% CI Lower"
            median_upper_months = "Median 95% CI Upper"
            hazardratio = "Hazard Ratio"
            hazardratiolowercl = "HR 95% CI Lower"
            hazardratioupercl = "HR 95% CI Upper"
            probchisq = "Log-rank p-value";
   run;

%mend survival_analysis_table;

/* Execute survival analysis */
%survival_analysis_table(
   data=inlib.survival_efficacy,
   time_var=aval,
   censor_var=cnsr,
   trt_var=trt01pn,
   trt_ref=0,
   strata_var=stratum,
   covariates=age ecog,
   pop_flag=efffl,
   alpha=0.05,
   timepoints=365 730,  /* 12 and 24 months in days */
   output_data=work.survival_results
);

/* Create publication-ready table */
title1 "Table 14.2.3 - Analysis of Overall Survival";
title2 "Kaplan-Meier Estimates and Cox Proportional Hazards Model"; 
title3 " ";

proc report data=work.survival_results nowd split='|'
           style(report)=[borderwidth=1 bordercolor=black]
           style(header)=[background=lightgray font_weight=bold];
           
   column trt01p total_subjects events median_survival_months median_lower_months 
          median_upper_months hazardratio hazardratiolowercl hazardratioupercl probchisq;
   
   define trt01p / "Treatment Group" width=20 flow
          style(column)=[just=left cellwidth=2in];
   define total_subjects / "N" width=6 format=comma6.
          style(column)=[just=center cellwidth=0.4in];
   define events / "Events" width=8 format=comma6.
          style(column)=[just=center cellwidth=0.5in];
   define median_survival_months / "Median Survival|(Months)" width=15 format=8.1
          style(column)=[just=center cellwidth=1in];
   define median_lower_months / "95% CI|Lower" width=10 format=8.1
          style(column)=[just=center cellwidth=0.6in];
   define median_upper_months / "95% CI|Upper" width=10 format=8.1
          style(column)=[just=center cellwidth=0.6in];
   define hazardratio / "Hazard Ratio*" width=12 format=8.2
          style(column)=[just=center cellwidth=0.8in];
   define hazardratiolowercl / "HR 95% CI|Lower" width=10 format=8.2
          style(column)=[just=center cellwidth=0.6in];
   define hazardratioupercl / "HR 95% CI|Upper" width=10 format=8.2
          style(column)=[just=center cellwidth=0.6in];
   define probchisq / "p-value†" width=10 format=pvalue6.4
          style(column)=[just=center cellwidth=0.6in];
          
   /* Add footnotes */
   compute after _page_;
      line " ";
      line "* Hazard ratio (Active Drug vs Placebo) from Cox model adjusted for age and ECOG";
      line "† Stratified log-rank test by baseline risk stratum"; 
      line "HR = Hazard Ratio; CI = Confidence Interval";
      line "Median survival and CI estimated using Kaplan-Meier method";
   endcomp;
run;

/* Survival rates at specific timepoints */
proc lifetest data=inlib.survival_efficacy plots=none timelist=365 730;
   where efffl = 'Y';
   time aval*cnsr(1);
   strata trt01pn;
   ods output survivalplot=survival_timepoints;
   title "Survival Rates at 12 and 24 Months";
run;

/* Format survival rates table */
data survival_rates_formatted;
   set survival_timepoints;
   where time in (365, 730);
   
   time_months = time / 30.4375;
   survival_pct = survival * 100;
   
   format time_months 3. survival_pct sdf_lower sdf_upper percent8.1;
   
   label time_months = "Time (Months)"
         survival_pct = "Survival Rate (%)"
         sdf_lower = "95% CI Lower"
         sdf_upper = "95% CI Upper";
run;

proc print data=survival_rates_formatted noobs;
   title "Survival Rates at Specific Timepoints";
   var trt01pn time_months survival_pct sdf_lower sdf_upper;
run;

/* Additional analyses */

/* Check proportional hazards assumption */
proc phreg data=inlib.survival_efficacy;
   where efffl = 'Y';
   class trt01pn;
   model aval*cnsr(1) = trt01pn / risklimits;
   assess ph / resample=1000;
   title "Proportional Hazards Assumption Test";
run;

/* Stratified Cox model */
proc phreg data=inlib.survival_efficacy;
   where efffl = 'Y';
   class trt01pn stratum;
   model aval*cnsr(1) = trt01pn / risklimits;
   strata stratum;
   hazardratio trt01pn / diff=ref;
   title "Stratified Cox Model by Baseline Risk";
run;

/* Generate Kaplan-Meier curves for visualization */
proc lifetest data=inlib.survival_efficacy plots=survival(cl test atrisk=0 to 900 by 90);
   where efffl = 'Y';
   time aval*cnsr(1);
   strata trt01pn;
   title "Kaplan-Meier Survival Curves";
run;

/* Export results for web application validation */
proc export data=work.survival_results
   outfile="/Users/srinivasanramanujam/Documents/AgenticAI/efficacyTables/sas-datasets/survival-analysis/survival_results.csv"
   dbms=csv replace;
run;

/* Summary for QC */
proc freq data=inlib.survival_efficacy;
   where efffl = 'Y';
   tables trt01pn*cnsr / norow nopct;
   title "Quality Control - Event Summary by Treatment";
run;

proc univariate data=inlib.survival_efficacy;
   where efffl = 'Y';
   class trt01pn;
   var aval;
   histogram aval;
   title "Quality Control - Time to Event Distribution";
run;
