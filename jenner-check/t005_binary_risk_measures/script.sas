/*******************************************************************************
* jenner-check bundle: binary_efficacy_analysis.sas risk-measures section
*
* This script combines two files from the source repo unmodified in logic:
*   1) sas-datasets/binary-response/binary_efficacy_data.sas (the DATA step
*      that generates work.binary_efficacy -- verbatim, streaminit-seeded)
*   2) sas-datasets/binary-response/binary_efficacy_analysis.sas -- the
*      standalone "Additional analysis" section (relative risk / risk
*      difference, and stratified Cochran-Mantel-Haenszel test), which does
*      not depend on the %binary_efficacy_table macro
*
* Substitution applied: `inlib.binary_efficacy` references become
* `work.binary_efficacy` -- the dataset produced in step 1 above, in the
* same job (the analysis script's `libname inlib "...";` hardcoded local
* path is not needed). No PROC options or statistics were changed.
*
* Note: this repo's binary_efficacy_analysis.sas also defines a
* %binary_efficacy_table macro whose Clopper-Pearson exact-CI calculation
* calls quantile('beta', ...) inside PROC SQL; that construct hits a
* separate Jenner gap unrelated to the PROC FREQ analyses below, so this
* bundle sticks to the two standalone PROC FREQ blocks that run cleanly.
*******************************************************************************/

/*******************************************************************************
* Program: binary_efficacy_data.sas
* Purpose: Generate test dataset for binary efficacy endpoint analysis
* Author: Efficacy Tables Web App Development Team
* Date: 2025-11-26
* 
* Description:
* This program creates a realistic binary efficacy dataset with 200 subjects
* randomized to active drug vs placebo. The dataset includes response rates
* of approximately 35% for active drug and 20% for placebo, with stratification
* by risk group and site effects.
*
* Output Dataset: work.binary_efficacy
* Variables: USUBJID, STUDYID, TRT01P, TRT01PN, SAFFL, EFFFL, RESPONSE, 
*           STRATUM, SITE, AGE, SEX
*******************************************************************************/

/* Set random seed for reproducible results */
data work.binary_efficacy;
   call streaminit(12345);
   
   /* Generate 200 subjects */
   do usubjid_num = 1 to 200;
      studyid = "STUDY001";
      usubjid = cats("SUBJ", put(usubjid_num, z6.));
      
      /* Random treatment assignment (1:1 ratio) */
      if rand('uniform') < 0.5 then do;
         trt01p = "Active Drug 10mg";
         trt01pn = 1;
         /* Higher response rate for active drug */
         base_response_rate = 0.35;
      end;
      else do;
         trt01p = "Placebo";  
         trt01pn = 0;
         base_response_rate = 0.20;
      end;
      
      /* Population flags */
      saffl = 'Y';
      efffl = 'Y';
      
      /* Stratification factor */
      if rand('uniform') < 0.6 then stratum = "High Risk";
      else stratum = "Low Risk";
      
      /* Study site (1-10) */
      site = ceil(rand('uniform') * 10);
      
      /* Demographics */
      age = 18 + rand('uniform') * 62;
      if rand('uniform') < 0.55 then sex = "F";
      else sex = "M";
      
      /* Adjust response rate based on prognostic factors */
      adjusted_rate = base_response_rate;
      
      /* Higher response in low risk stratum */
      if stratum = "Low Risk" then adjusted_rate = adjusted_rate + 0.15;
      
      /* Site effect (sites 1-3 have slightly higher response) */
      if site in (1,2,3) then adjusted_rate = adjusted_rate + 0.05;
      
      /* Age effect (younger patients respond better) */
      if age < 50 then adjusted_rate = adjusted_rate + 0.05;
      
      /* Ensure rate stays within bounds */
      if adjusted_rate > 0.8 then adjusted_rate = 0.8;
      if adjusted_rate < 0.05 then adjusted_rate = 0.05;
      
      /* Generate binary response */
      response = rand('bernoulli', adjusted_rate);
      
      /* Add some missing efficacy assessments (~5%) */
      if rand('uniform') < 0.05 then efffl = 'N';
      
      output;
   end;
   
   /* Apply formats and labels */
   format usubjid $12. studyid $10. trt01p $20. stratum $10. sex $1.;
   
   label usubjid = "Unique Subject Identifier"
         studyid = "Study Identifier"  
         trt01p = "Planned Treatment"
         trt01pn = "Planned Treatment (N)"
         saffl = "Safety Population Flag"
         efffl = "Efficacy Population Flag" 
         response = "Binary Response (0=No, 1=Yes)"
         stratum = "Randomization Stratum"
         site = "Study Site Number"
         age = "Age (Years)"
         sex = "Sex";
         
   drop usubjid_num base_response_rate adjusted_rate;
run;

/* Additional analysis: Odds ratio and risk measures */
proc freq data=work.binary_efficacy;
   where efffl = 'Y';
   tables trt01pn * response / relrisk riskdiff;
   title "Risk Measures and Odds Ratio Analysis";
run;

/* Stratified analysis by risk group */
proc freq data=work.binary_efficacy;
   where efffl = 'Y';
   tables stratum * trt01pn * response / cmh;
   title "Stratified Analysis by Risk Group";
   title2 "Cochran-Mantel-Haenszel Test";
run;
