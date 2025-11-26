/*******************************************************************************
* Program: continuous_efficacy_data.sas
* Purpose: Generate test dataset for continuous efficacy endpoint analysis
* Author: Efficacy Tables Web App Development Team
* Date: 2025-11-26
* 
* Description:
* This program creates a realistic continuous efficacy dataset for ANCOVA
* analysis with 200 subjects measured at baseline and 3 post-baseline visits.
* The endpoint is a disease activity score where lower values indicate improvement.
* Treatment effect increases over time with active drug showing superior efficacy.
*
* Output Dataset: work.continuous_efficacy  
* Variables: USUBJID, STUDYID, TRT01P, TRT01PN, EFFFL, AVISIT, AVISITN,
*           AVAL, BASE, CHG, SITE, AGE, SEX, STRATUM
*******************************************************************************/

/* Set random seed for reproducible results */
data work.continuous_efficacy;
   call streaminit(54321);
   
   /* Generate 200 subjects with multiple visits */
   do usubjid_num = 1 to 200;
      studyid = "STUDY001";
      usubjid = cats("SUBJ", put(usubjid_num, z6.));
      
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
      site = ceil(rand('uniform') * 8); /* Sites 1-8 */
      age = 25 + rand('uniform') * 55; /* Age 25-80 */
      sex = ifc(rand('uniform') < 0.58, "F", "M");
      stratum = ifc(rand('uniform') < 0.45, "High Baseline Score", "Low Baseline Score");
      
      /* Generate baseline score (disease activity: higher = worse) */
      if stratum = "High Baseline Score" then
         base = 45 + rand('normal') * 8;
      else  
         base = 35 + rand('normal') * 6;
         
      /* Ensure reasonable baseline range */
      if base < 15 then base = 15;
      if base > 75 then base = 75;
      
      /* Generate visits: Baseline, Week 4, Week 8, Week 12 */
      do visit_num = 0 to 3;
         select (visit_num);
            when (0) do; 
               avisit = "Baseline"; 
               avisitn = 0; 
            end;
            when (1) do; 
               avisit = "Week 4"; 
               avisitn = 4; 
            end;
            when (2) do; 
               avisit = "Week 8"; 
               avisitn = 8; 
            end;
            when (3) do; 
               avisit = "Week 12"; 
               avisitn = 12; 
            end;
         end;
         
         if avisitn = 0 then do;
            /* Baseline visit */
            aval = base;
            chg = .;
            pchg = .;
         end;
         else do;
            /* Post-baseline visits with treatment effect */
            
            /* Placebo shows minimal improvement */
            if trt01pn = 0 then do;
               improvement = (avisitn/12) * 2 + rand('normal') * 2.5;
               /* Add some patients who worsen */
               if rand('uniform') < 0.2 then improvement = improvement - rand('uniform') * 3;
            end;
            /* Active drug shows progressive improvement */
            else do;
               improvement = (avisitn/12) * 10 + rand('normal') * 3;
               /* Adjust for baseline severity */
               if base > 50 then improvement = improvement + 2;
            end;
            
            /* Site effect (sites 1-3 have better outcomes) */
            if site in (1,2,3) then improvement = improvement + 1.5;
            
            /* Age effect (older patients improve less) */
            if age > 65 then improvement = improvement - 1;
            
            /* Calculate post-baseline value */
            aval = base - improvement;
            if aval < 0 then aval = 0; /* Floor effect */
            if aval > base then aval = base; /* Can't get worse than baseline */
            
            chg = aval - base;
            pchg = (chg / base) * 100;
         end;
         
         /* Add missing data pattern (~8% dropout by Week 12) */
         if avisitn > 0 then do;
            dropout_prob = (avisitn/12) * 0.08;
            /* Higher dropout in placebo group */
            if trt01pn = 0 then dropout_prob = dropout_prob * 1.3;
            /* Higher dropout in high baseline score patients */
            if stratum = "High Baseline Score" then dropout_prob = dropout_prob * 1.2;
            
            if rand('uniform') < dropout_prob then do;
               aval = .;
               chg = .;
               pchg = .;
            end;
         end;
         
         output;
      end;
   end;
   
   /* Apply formats and labels */
   format usubjid $12. studyid $10. trt01p $20. avisit $15. sex $1.;
   
   label usubjid = "Unique Subject Identifier"
         studyid = "Study Identifier"
         trt01p = "Planned Treatment"
         trt01pn = "Planned Treatment (N)"
         efffl = "Efficacy Population Flag"
         avisit = "Analysis Visit"
         avisitn = "Analysis Visit (Week)"
         aval = "Analysis Value"
         base = "Baseline Value"
         chg = "Change from Baseline" 
         pchg = "Percent Change from Baseline"
         site = "Study Site Number"
         age = "Age (Years)"
         sex = "Sex"
         stratum = "Baseline Severity Stratum";
         
   drop usubjid_num visit_num improvement dropout_prob;
run;

/* Print dataset summary */
proc print data=work.continuous_efficacy(obs=20);
   title "Continuous Efficacy Dataset - First 20 Records";
run;

proc means data=work.continuous_efficacy n nmiss mean std min max;
   title "Continuous Efficacy Dataset - Summary Statistics";
   class trt01pn avisitn;
   var aval chg;
run;

/* Check missing data patterns */
proc freq data=work.continuous_efficacy;
   title "Missing Data Pattern by Visit";
   tables avisitn * (aval chg) / missing;
run;

/* Save dataset permanently */
libname outlib "/Users/srinivasanramanujam/Documents/AgenticAI/efficacyTables/sas-datasets/continuous-ancova";

data outlib.continuous_efficacy;
   set work.continuous_efficacy;
run;

proc contents data=outlib.continuous_efficacy;
   title "Continuous Efficacy Dataset - Variable Metadata";
run;
