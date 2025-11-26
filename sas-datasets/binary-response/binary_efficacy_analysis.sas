/*******************************************************************************
* Program: binary_efficacy_analysis.sas
* Purpose: Analysis program for binary efficacy endpoint
* Author: Efficacy Tables Web App Development Team
* Date: 2025-11-26
* 
* Description:
* This program performs comprehensive analysis of binary efficacy endpoints
* including response rates, confidence intervals, Fisher's exact test,
* odds ratios, risk ratios, and risk differences. The program produces
* publication-ready tables suitable for regulatory submissions.
*
* Input Dataset: binary_efficacy
* Output: Formatted efficacy summary table
*******************************************************************************/

/* Define library for input data */
libname inlib "/Users/srinivasanramanujam/Documents/AgenticAI/efficacyTables/sas-datasets/binary-response";

/* Binary Efficacy Analysis Macro */
%macro binary_efficacy_table(
   data=,           /* Input dataset */
   trt_var=,        /* Treatment variable */
   trt_ref=,        /* Reference treatment value */  
   response_var=,   /* Binary response variable (0/1) */
   pop_flag=,       /* Population flag variable */
   strata_var=,     /* Stratification variable (optional) */
   alpha=0.05,      /* Alpha level for confidence intervals */
   output_data=     /* Output dataset name */
);

   /* Filter to analysis population */
   data analysis_data;
      set &data;
      where &pop_flag = 'Y' and not missing(&response_var) and not missing(&trt_var);
   run;
   
   /* Calculate summary statistics by treatment */
   proc freq data=analysis_data noprint;
      tables &trt_var * &response_var / out=freq_summary outpct sparse;
   run;
   
   /* Reshape and calculate response rates with exact CI */
   proc sql;
      create table response_summary as
      select 
         &trt_var,
         sum(count) as n,
         sum(case when &response_var=1 then count else 0 end) as responders,
         calculated responders / calculated n as response_rate,
         /* Exact binomial confidence intervals using Clopper-Pearson method */
         quantile('beta', %sysevalf(&alpha/2), calculated responders, calculated n - calculated responders + 1) as ci_lower,
         quantile('beta', %sysevalf(1-&alpha/2), calculated responders + 1, calculated n - calculated responders) as ci_upper
      from freq_summary
      group by &trt_var
      order by &trt_var;
   quit;
   
   /* Fisher's exact test and measures of association */
   %if &strata_var = %then %do;
      /* Unstratified analysis */
      proc freq data=analysis_data;
         tables &trt_var * &response_var / fisher exact measures cl;
         output out=test_results fisher exact measures;
         ods output FishersExact=fishers_out CrossTabFreqs=crosstab_out;
      run;
   %end;
   %else %do;
      /* Stratified analysis using Cochran-Mantel-Haenszel */
      proc freq data=analysis_data;
         tables &strata_var * &trt_var * &response_var / cmh;
         output out=test_results cmh;
         ods output CMH=cmh_out;
      run;
   %end;
   
   /* Calculate treatment differences and ratios */
   proc sql;
      create table treatment_comparison as
      select 
         a.response_rate as active_rate,
         a.ci_lower as active_ci_lower,
         a.ci_upper as active_ci_upper,
         p.response_rate as placebo_rate, 
         p.ci_lower as placebo_ci_lower,
         p.ci_upper as placebo_ci_upper,
         /* Risk difference */
         a.response_rate - p.response_rate as risk_diff,
         /* Risk ratio */
         a.response_rate / p.response_rate as risk_ratio,
         /* Odds ratio calculation */
         (a.responders * (p.n - p.responders)) / ((a.n - a.responders) * p.responders) as odds_ratio
      from response_summary a, response_summary p
      where a.&trt_var ne &trt_ref and p.&trt_var = &trt_ref;
   quit;
   
   /* Combine all results for final table */
   data &output_data;
      merge response_summary test_results;
      
      /* Convert to percentages for display */
      response_rate_pct = response_rate * 100;
      ci_lower_pct = ci_lower * 100;
      ci_upper_pct = ci_upper * 100;
      
      /* Format for publication */
      format response_rate_pct ci_lower_pct ci_upper_pct 5.1
             n responders comma6.
             _pexact_ pvalue6.4;
             
      label response_rate_pct = "Response Rate (%)"
            ci_lower_pct = "95% CI Lower Bound (%)"
            ci_upper_pct = "95% CI Upper Bound (%)"
            n = "Number of Subjects"
            responders = "Number of Responders" 
            _pexact_ = "Fisher's Exact p-value";
   run;

%mend binary_efficacy_table;

/* Execute the analysis */
%binary_efficacy_table(
   data=inlib.binary_efficacy,
   trt_var=trt01pn,
   trt_ref=0,
   response_var=response,
   pop_flag=efffl,
   alpha=0.05,
   output_data=work.binary_results
);

/* Create publication-ready table using PROC REPORT */
title1 "Table 14.2.1 - Summary of Binary Response Rate by Treatment Group";
title2 "Efficacy Analysis Set";
title3 " ";

proc report data=work.binary_results nowd split='|' 
           style(report)=[borderwidth=1 bordercolor=black]
           style(header)=[background=lightgray font_weight=bold];
   
   column trt01p n responders response_rate_pct ci_lower_pct ci_upper_pct _pexact_;
   
   define trt01p / "Treatment Group" width=20 flow
          style(column)=[just=left cellwidth=2in];
   define n / "N" width=8 format=comma6.
          style(column)=[just=center cellwidth=0.5in]; 
   define responders / "Responders|n (%)" width=12 format=comma6.
          style(column)=[just=center cellwidth=0.7in];
   define response_rate_pct / "Response Rate|(%)" width=12 format=5.1  
          style(column)=[just=center cellwidth=0.7in];
   define ci_lower_pct / "95% CI|Lower" width=10 format=5.1
          style(column)=[just=center cellwidth=0.6in];
   define ci_upper_pct / "95% CI|Upper" width=10 format=5.1
          style(column)=[just=center cellwidth=0.6in]; 
   define _pexact_ / "p-value*" width=10 format=pvalue6.4
          style(column)=[just=center cellwidth=0.6in];
          
   /* Add footnotes */
   compute after _page_;
      line " ";
      line "* Fisher's exact test for treatment comparison";
      line "CI = Confidence Interval";
      line "Response rate calculated using exact binomial method (Clopper-Pearson)";
   endcomp;
run;

/* Additional analysis: Odds ratio and risk measures */
proc freq data=inlib.binary_efficacy;
   where efffl = 'Y';
   tables trt01pn * response / relrisk riskdiff;
   title "Risk Measures and Odds Ratio Analysis";
run;

/* Stratified analysis by risk group */
proc freq data=inlib.binary_efficacy;
   where efffl = 'Y';
   tables stratum * trt01pn * response / cmh;
   title "Stratified Analysis by Risk Group";
   title2 "Cochran-Mantel-Haenszel Test";
run;

/* Export results to CSV for web application validation */
proc export data=work.binary_results
   outfile="/Users/srinivasanramanujam/Documents/AgenticAI/efficacyTables/sas-datasets/binary-response/binary_results.csv"
   dbms=csv replace;
run;

/* Summary statistics for QC */
proc means data=inlib.binary_efficacy n nmiss mean std min max;
   where efffl = 'Y';
   class trt01pn;
   var response age;
   title "Quality Control - Summary Statistics";
run;
