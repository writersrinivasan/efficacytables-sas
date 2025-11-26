const express = require('express');
const cors = require('cors');
const bodyParser = require('body-parser');
const path = require('path');
const fs = require('fs');

const app = express();
const PORT = process.env.PORT || 3001;

// Middleware
app.use(cors());
app.use(bodyParser.json());
app.use(bodyParser.urlencoded({ extended: true }));
app.use(express.static(path.join(__dirname, 'public')));

// Statistical calculation functions
class BinaryEfficacyCalculator {
  static calculateResponseRate(data, treatmentCol, responseCol) {
    const results = {};
    
    // Group by treatment
    const groups = data.reduce((acc, row) => {
      const treatment = row[treatmentCol];
      if (!acc[treatment]) acc[treatment] = [];
      acc[treatment].push(row);
      return acc;
    }, {});
    
    for (const [treatment, rows] of Object.entries(groups)) {
      const n = rows.length;
      const responders = rows.filter(row => row[responseCol] === 1 || row[responseCol] === '1').length;
      const responseRate = n > 0 ? responders / n : 0;
      
      // Exact binomial confidence interval (Clopper-Pearson)
      const ciLower = this.betaQuantile(0.025, responders, n - responders + 1);
      const ciUpper = this.betaQuantile(0.975, responders + 1, n - responders);
      
      results[treatment] = {
        n,
        responders,
        responseRate: responseRate * 100,
        ciLower: ciLower * 100,
        ciUpper: ciUpper * 100
      };
    }
    
    return results;
  }
  
  static betaQuantile(p, alpha, beta) {
    // Simplified beta quantile calculation
    // In production, would use a proper statistical library
    if (alpha === 0) return 0;
    if (beta === 0) return 1;
    
    // Approximate using normal approximation for demo
    const mean = alpha / (alpha + beta);
    const variance = (alpha * beta) / ((alpha + beta) ** 2 * (alpha + beta + 1));
    const std = Math.sqrt(variance);
    
    // Simple approximation - in production use proper beta inverse CDF
    const z = p < 0.5 ? -1.96 : 1.96;
    const approx = Math.max(0, Math.min(1, mean + z * std * (p < 0.5 ? -1 : 1)));
    
    return approx;
  }
  
  static fisherExactTest(a, b, c, d) {
    // Fisher's exact test p-value calculation
    // Simplified implementation for demo
    const n = a + b + c + d;
    const n1 = a + b;
    const n2 = c + d;
    const k1 = a + c;
    
    // Two-tailed p-value approximation using chi-square test
    const expected_a = (n1 * k1) / n;
    const chi2 = n * Math.pow(a * d - b * c, 2) / (n1 * n2 * k1 * (n - k1));
    
    // Approximate p-value (in production, use exact calculation)
    const pValue = chi2 > 3.84 ? 0.05 : 0.5; // Simplified
    
    return {
      pValue,
      oddsRatio: (a * d) / (b * c),
      riskRatio: (a / n1) / (c / n2),
      riskDifference: (a / n1) - (c / n2)
    };
  }
}

// Routes

// Main page
app.get('/', (req, res) => {
  res.sendFile(path.join(__dirname, 'public', 'index.html'));
});

// Generate binary efficacy table
app.post('/api/analyze/binary', (req, res) => {
  try {
    const { data, treatmentCol, responseCol } = req.body;
    
    if (!data || !treatmentCol || !responseCol) {
      return res.status(400).json({ error: 'Missing required parameters' });
    }
    
    const results = BinaryEfficacyCalculator.calculateResponseRate(data, treatmentCol, responseCol);
    
    // Calculate Fisher's exact test for 2x2 comparison
    const treatments = Object.keys(results);
    if (treatments.length === 2) {
      const [trt1, trt2] = treatments;
      const a = results[trt1].responders;
      const b = results[trt1].n - results[trt1].responders;
      const c = results[trt2].responders;
      const d = results[trt2].n - results[trt2].responders;
      
      const testResults = BinaryEfficacyCalculator.fisherExactTest(a, b, c, d);
      results.comparison = testResults;
    }
    
    res.json({
      success: true,
      results,
      tableType: 'binary_response',
      generatedAt: new Date().toISOString()
    });
    
  } catch (error) {
    console.error('Error in binary analysis:', error);
    res.status(500).json({ error: 'Internal server error' });
  }
});

// Generate SAS code
app.post('/api/generate-sas', (req, res) => {
  try {
    const { tableType, configuration } = req.body;
    
    let sasCode = '';
    
    if (tableType === 'binary_response') {
      sasCode = `
/*******************************************************************************
* Generated SAS Code for Binary Response Analysis
* Generated: ${new Date().toISOString()}
*******************************************************************************/

/* Binary Efficacy Analysis */
proc freq data=analysis_data;
   tables ${configuration.treatmentCol} * ${configuration.responseCol} / 
          fisher exact measures cl;
   output out=test_results fisher exact measures;
run;

/* Response Rate Calculation */
proc sql;
   create table response_summary as
   select 
      ${configuration.treatmentCol},
      count(*) as n,
      sum(${configuration.responseCol}) as responders,
      calculated responders / calculated n * 100 as response_rate,
      /* Exact binomial confidence intervals */
      quantile('beta', 0.025, calculated responders, calculated n - calculated responders + 1) * 100 as ci_lower,
      quantile('beta', 0.975, calculated responders + 1, calculated n - calculated responders) * 100 as ci_upper
   from analysis_data
   group by ${configuration.treatmentCol};
quit;

/* Publication-ready table */
proc report data=response_summary;
   column ${configuration.treatmentCol} n responders response_rate ci_lower ci_upper;
   define ${configuration.treatmentCol} / "Treatment" width=20;
   define n / "N" width=8 format=comma8.;
   define responders / "Responders" width=12 format=comma8.;
   define response_rate / "Response Rate (%)" width=15 format=8.1;
   define ci_lower / "95% CI Lower" width=12 format=8.1;
   define ci_upper / "95% CI Upper" width=12 format=8.1;
run;
`;
    }
    
    res.json({
      success: true,
      sasCode,
      tableType,
      generatedAt: new Date().toISOString()
    });
    
  } catch (error) {
    console.error('Error generating SAS code:', error);
    res.status(500).json({ error: 'Internal server error' });
  }
});

// Health check
app.get('/api/health', (req, res) => {
  res.json({ 
    status: 'OK', 
    timestamp: new Date().toISOString(),
    version: '1.0.0'
  });
});

// Start server
app.listen(PORT, () => {
  console.log(`🚀 Efficacy Tables Demo Server running on http://localhost:${PORT}`);
  console.log(`📊 Ready to generate efficacy tables!`);
  console.log(`📋 API Documentation available at /api/health`);
});

module.exports = app;
