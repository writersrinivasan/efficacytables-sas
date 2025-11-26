/*******************************************************************************
* Program: survival_efficacy_data.sas
* Purpose: Generate test dataset for time-to-event efficacy analysis
* Author: Efficacy Tables Web App Development Team
* Date: 2025-11-26
* 
* Description:
* This program creates a realistic time-to-event dataset for survival analysis
* with 200 subjects randomized to active drug vs placebo. The endpoint is
* overall survival with median survival of ~15 months for active drug and
* ~11 months for placebo. The dataset includes appropriate censoring patterns
* and prognostic factors.
*
* Output Dataset: work.survival_efficacy
* Variables: USUBJID, STUDYID, TRT01P, TRT01PN, EFFFL, AVAL, CNSR, STRATUM,
*           SITE, AGE, SEX, ECOG, BASELINE_RISK
*******************************************************************************/

/* Set random seed for reproducible results */
data work.survival_efficacy;
   call streaminit(98765);
   
   /* Generate 200 subjects */
   do usubjid_num = 1 to 200;
      studyid = "STUDY001";
      usubjid = cats("SUBJ", put(usubjid_num, z6.));
      
      /* Treatment assignment */
      if rand('uniform') < 0.5 then do;
         trt01p = "Active Drug 10mg";
         trt01pn = 1;
         /* Better survival for active drug (median ~15 months) */
         median_days = 15 * 30.4375;
      end;
      else do;
         trt01p = "Placebo";
         trt01pn = 0;
         /* Standard survival for placebo (median ~11 months) */
         median_days = 11 * 30.4375;
      end;
      
      efffl = 'Y';
      site = ceil(rand('uniform') * 12); /* Sites 1-12 */
      age = 45 + rand('uniform') * 35; /* Age 45-80 */
      sex = ifc(rand('uniform') < 0.42, "F", "M");
      
      /* ECOG Performance Status (0-3) */
      ecog_prob = rand('uniform');
      if ecog_prob < 0.35 then ecog = 0;
      else if ecog_prob < 0.70 then ecog = 1;
      else if ecog_prob < 0.90 then ecog = 2;
      else ecog = 3;
      
      /* Stratification factor based on baseline risk */
      baseline_risk_score = 0;
      if age > 65 then baseline_risk_score = baseline_risk_score + 2;
      if ecog >= 2 then baseline_risk_score = baseline_risk_score + 2;  
      if sex = "M" then baseline_risk_score = baseline_risk_score + 1;
      
      if baseline_risk_score >= 3 then stratum = "High Risk";
      else stratum = "Low Risk";
      
      /* Adjust median survival by prognostic factors */
      adjusted_median = median_days;
      
      /* High risk patients have worse prognosis */
      if stratum = "High Risk" then adjusted_median = adjusted_median * 0.65;
      
      /* Site effects */
      if site in (1,2,3,4) then adjusted_median = adjusted_median * 1.15; /* Academic centers */
      else if site in (9,10,11,12) then adjusted_median = adjusted_median * 0.85; /* Community sites */
      
      /* Additional age effect */
      if age > 75 then adjusted_median = adjusted_median * 0.80;
      
      /* Generate survival time using exponential distribution */
      lambda = log(2) / adjusted_median;
      survival_time = -log(rand('uniform')) / lambda;
      
      /* Administrative censoring at 30 months */
      admin_censor_time = 30 * 30.4375;
      
      /* Random censoring (dropout) - higher rate early in study */
      random_censor_time = .;
      if rand('uniform') < 0.20 then do; /* 20% random censoring */
         /* Earlier dropout more likely */
         censor_hazard = 0.0015; /* Constant hazard for dropout */
         random_censor_time = -log(rand('uniform')) / censor_hazard;
      end;
      
      /* Determine final analysis time and censoring status */
      aval = survival_time;
      cnsr = 0; /* Event occurred */
      censor_reason = "Event";
      
      /* Apply administrative censoring */
      if survival_time > admin_censor_time then do;
         aval = admin_censor_time;
         cnsr = 1;
         censor_reason = "Administrative";
      end;
      
      /* Apply random censoring if earlier than event/admin censoring */
      if not missing(random_censor_time) and random_censor_time < aval then do;
         aval = random_censor_time;
         cnsr = 1;
         censor_reason = "Dropout";
      end;
      
      /* Round to nearest day and ensure minimum follow-up */
      aval = max(1, round(aval, 1));
      
      /* Create additional time variables */
      aval_months = aval / 30.4375;
      
      output;
   end;
   
   /* Apply formats and labels */
   format usubjid $12. studyid $10. trt01p $20. sex $1. stratum $15. censor_reason $15.;
   
   label usubjid = "Unique Subject Identifier"
         studyid = "Study Identifier"
         trt01p = "Planned Treatment"
         trt01pn = "Planned Treatment (N)"
         efffl = "Efficacy Population Flag"
         aval = "Time to Event (Days)"
         aval_months = "Time to Event (Months)"
         cnsr = "Censoring (0=Event, 1=Censored)"
         stratum = "Baseline Risk Stratum" 
         site = "Study Site Number"
         age = "Age (Years)"
         sex = "Sex"
         ecog = "ECOG Performance Status"
         baseline_risk_score = "Baseline Risk Score"
         censor_reason = "Censoring Reason";
         
   drop usubjid_num median_days adjusted_median lambda survival_time 
        admin_censor_time random_censor_time ecog_prob baseline_risk_score censor_hazard;
run;

/* Print dataset summary */
proc print data=work.survival_efficacy(obs=15);
   title "Survival Efficacy Dataset - First 15 Records";
run;

/* Summary statistics by treatment */
proc means data=work.survival_efficacy n mean std min median max;
   title "Survival Efficacy Dataset - Time to Event Summary";
   class trt01pn;
   var aval aval_months;
run;

/* Event and censoring summary */
proc freq data=work.survival_efficacy;
   title "Event and Censoring Summary";
   tables trt01pn*cnsr / norow nopct;
   tables stratum*cnsr / norow nopct;
   tables censor_reason / missing;
run;

/* Kaplan-Meier plot for initial assessment */
proc lifetest data=work.survival_efficacy plots=survival(cl);
   time aval*cnsr(1);
   strata trt01pn;
   title "Kaplan-Meier Survival Curves by Treatment";
run;

/* Save dataset permanently */
libname outlib "/Users/srinivasanramanujam/Documents/AgenticAI/efficacyTables/sas-datasets/survival-analysis";

data outlib.survival_efficacy;
   set work.survival_efficacy;
run;

proc contents data=outlib.survival_efficacy;
   title "Survival Efficacy Dataset - Variable Metadata";
run;
