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

/* Print dataset summary */
proc print data=work.binary_efficacy(obs=10);
   title "Binary Efficacy Dataset - First 10 Records";
run;

proc freq data=work.binary_efficacy;
   title "Binary Efficacy Dataset - Summary Statistics";
   tables trt01p*response / norow nopct;
   tables stratum*response / norow nopct;
run;

/* Save dataset permanently */
libname outlib "/Users/srinivasanramanujam/Documents/AgenticAI/efficacyTables/sas-datasets/binary-response";

data outlib.binary_efficacy;
   set work.binary_efficacy;
run;

proc contents data=outlib.binary_efficacy;
   title "Binary Efficacy Dataset - Variable Metadata";
run;
