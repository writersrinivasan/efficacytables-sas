/*******************************************************************************
* Program: longitudinal_efficacy_data.sas
* Purpose: Generate test dataset for longitudinal efficacy analysis (MMRM)
* Author: Efficacy Tables Web App Development Team
* Date: 2025-11-26
* 
* Description:
* This program creates a realistic longitudinal efficacy dataset for Mixed Model
* for Repeated Measures (MMRM) analysis with 200 subjects measured at baseline
* and 4 post-baseline visits. The endpoint is a pain score where lower values
* indicate improvement. The dataset includes realistic missing data patterns
* and within-subject correlations.
*
* Output Dataset: work.longitudinal_efficacy
* Variables: USUBJID, STUDYID, TRT01P, TRT01PN, EFFFL, AVISIT, AVISITN,
*           AVAL, BASE, CHG, PCHG, SITE, AGE, SEX, DROPOUT
*******************************************************************************/

/* Set random seed for reproducible results */
data work.longitudinal_efficacy;
   call streaminit(11111);
   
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
      site = ceil(rand('uniform') * 10); /* Sites 1-10 */
      age = 30 + rand('uniform') * 50; /* Age 30-80 */
      sex = ifc(rand('uniform') < 0.62, "F", "M");
      
      /* Generate baseline pain score (0-100, higher = more pain) */
      base = 55 + rand('normal') * 12;
      if base < 30 then base = 30; /* Minimum enrollment criteria */
      if base > 90 then base = 90;
      
      /* Individual subject random effect for within-subject correlation */
      subject_effect = rand('normal') * 3;
      
      /* Determine dropout pattern (MCAR and MAR components) */
      dropout = 0; /* No dropout initially */
      dropout_visit = 999; /* Visit when dropout occurs */
      
      /* Random dropout (MCAR) - 5% per visit */
      if rand('uniform') < 0.05 then do;
         dropout_visit = 1;
         dropout = 1;
      end;
      else if rand('uniform') < 0.08 then do;
         dropout_visit = 2; 
         dropout = 1;
      end;
      else if rand('uniform') < 0.12 then do;
         dropout_visit = 3;
         dropout = 1;
      end;
      else if rand('uniform') < 0.15 then do;
         dropout_visit = 4;
         dropout = 1;
      end;
      
      /* Missing At Random (MAR) dropout - higher baseline scores more likely */
      if base > 75 and rand('uniform') < 0.25 then do;
         dropout_visit = 2 + ceil(rand('uniform') * 2); /* Drop at visit 2-4 */
         dropout = 1;
      end;
      
      /* Generate visits: Baseline, Week 2, Week 4, Week 8, Week 12 */
      do visit_num = 0 to 4;
         select (visit_num);
            when (0) do; 
               avisit = "Baseline"; 
               avisitn = 0; 
            end;
            when (1) do; 
               avisit = "Week 2"; 
               avisitn = 2; 
            end;
            when (2) do; 
               avisit = "Week 4"; 
               avisitn = 4; 
            end;
            when (3) do; 
               avisit = "Week 8"; 
               avisitn = 8; 
            end;
            when (4) do; 
               avisit = "Week 12"; 
               avisitn = 12; 
            end;
         end;
         
         /* Skip visits after dropout */
         if visit_num >= dropout_visit then goto next_subject;
         
         if avisitn = 0 then do;
            /* Baseline visit */
            aval = base;
            chg = .;
            pchg = .;
         end;
         else do;
            /* Post-baseline visits with treatment effect */
            
            /* Placebo shows modest improvement early, plateaus */
            if trt01pn = 0 then do;
               if avisitn = 2 then improvement = 3 + rand('normal') * 2;
               else if avisitn = 4 then improvement = 5 + rand('normal') * 2.5;
               else if avisitn = 8 then improvement = 5.5 + rand('normal') * 3;
               else if avisitn = 12 then improvement = 5.8 + rand('normal') * 3.5;
            end;
            /* Active drug shows progressive improvement */
            else do;
               if avisitn = 2 then improvement = 8 + rand('normal') * 2.5;
               else if avisitn = 4 then improvement = 15 + rand('normal') * 3;
               else if avisitn = 8 then improvement = 22 + rand('normal') * 4;
               else if avisitn = 12 then improvement = 25 + rand('normal') * 4.5;
            end;
            
            /* Add within-subject correlation via subject effect */
            improvement = improvement + subject_effect;
            
            /* Site effect */
            if site in (1,2,3) then improvement = improvement + 2; /* Better sites */
            if site in (8,9,10) then improvement = improvement - 1.5; /* Worse sites */
            
            /* Age effect (older patients improve less) */
            if age > 65 then improvement = improvement - 2;
            
            /* Sex effect (females respond better) */
            if sex = "F" then improvement = improvement + 1.5;
            
            /* Baseline severity effect (higher baseline, more room for improvement) */
            if base > 70 then improvement = improvement + 3;
            else if base < 50 then improvement = improvement - 2;
            
            /* Calculate post-baseline value */
            aval = base - improvement;
            if aval < 0 then aval = 0; /* Floor effect */
            if aval > base + 5 then aval = base + 5; /* Limit worsening */
            
            chg = aval - base;
            if base > 0 then pchg = (chg / base) * 100;
            else pchg = .;
            
            /* Add some visit-specific missing data (intermittent) */
            if rand('uniform') < 0.03 then do; /* 3% intermittent missing */
               aval = .;
               chg = .;
               pchg = .;
            end;
         end;
         
         output;
      end;
      
      next_subject:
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
         aval = "Analysis Value (Pain Score)"
         base = "Baseline Value"
         chg = "Change from Baseline" 
         pchg = "Percent Change from Baseline"
         site = "Study Site Number"
         age = "Age (Years)"
         sex = "Sex"
         dropout = "Dropout Flag";
         
   drop usubjid_num visit_num improvement subject_effect dropout_visit;
run;

/* Print dataset summary */
proc print data=work.longitudinal_efficacy(obs=25);
   title "Longitudinal Efficacy Dataset - First 25 Records";
run;

/* Summary statistics by visit and treatment */
proc means data=work.longitudinal_efficacy n nmiss mean std min max;
   title "Longitudinal Efficacy Dataset - Summary by Visit and Treatment";
   class trt01pn avisitn;
   var aval chg;
run;

/* Missing data pattern analysis */
proc freq data=work.longitudinal_efficacy;
   title "Missing Data Pattern by Visit";
   tables avisitn * (aval chg) / missing;
run;

/* Check within-subject correlation structure */
proc transpose data=work.longitudinal_efficacy(where=(not missing(aval))) 
               out=wide_data prefix=visit_;
   by usubjid trt01pn;
   id avisitn;
   var aval;
run;

proc corr data=wide_data;
   var visit_0 visit_2 visit_4 visit_8 visit_12;
   title "Within-Subject Correlation Matrix";
run;

/* Analyze dropout patterns */
data dropout_analysis;
   set work.longitudinal_efficacy;
   by usubjid;
   retain last_visit;
   
   if first.usubjid then last_visit = 0;
   
   if not missing(aval) then last_visit = avisitn;
   
   if last.usubjid then do;
      if last_visit < 12 then completed_study = 0;
      else completed_study = 1;
      output;
   end;
   
   keep usubjid trt01pn base last_visit completed_study;
run;

proc freq data=dropout_analysis;
   tables trt01pn * completed_study / norow nopct;
   title "Study Completion by Treatment";
run;

proc means data=dropout_analysis;
   where completed_study = 0;
   class trt01pn;
   var last_visit;
   title "Last Visit for Dropouts by Treatment";
run;

/* Save dataset permanently */
libname outlib "/Users/srinivasanramanujam/Documents/AgenticAI/efficacyTables/sas-datasets/longitudinal-mmrm";

data outlib.longitudinal_efficacy;
   set work.longitudinal_efficacy;
run;

proc contents data=outlib.longitudinal_efficacy;
   title "Longitudinal Efficacy Dataset - Variable Metadata";
run;
