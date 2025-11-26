# Efficacy Tables Demo Application

A working demonstration of the efficacy tables web application concept.

## 🚀 Quick Start

1. **Install dependencies:**
   ```bash
   cd /Users/srinivasanramanujam/Documents/AgenticAI/efficacyTables/demo-app
   npm install
   ```

2. **Start the server:**
   ```bash
   npm start
   ```

3. **Open your browser:**
   Navigate to `http://localhost:3001`

## 🎯 Features

- **Binary Response Analysis** - Calculate response rates with exact confidence intervals
- **Statistical Tests** - Fisher's exact test, odds ratios, risk ratios  
- **SAS Code Generation** - Automatically generate production-ready SAS programs
- **Interactive Interface** - Real-time analysis and preview
- **JSON Data Input** - Flexible data format support

## 📊 Sample Usage

The demo includes sample data for testing. You can also try your own data in JSON format:

```json
[
    {"subject": "001", "treatment": "Active Drug", "response": 1},
    {"subject": "002", "treatment": "Active Drug", "response": 0},
    {"subject": "003", "treatment": "Placebo", "response": 0}
]
```

## 🔧 API Endpoints

- `GET /` - Main application interface
- `POST /api/analyze/binary` - Binary efficacy analysis
- `POST /api/generate-sas` - SAS code generation
- `GET /api/health` - Server health check

## 🎓 Educational Value

This demo demonstrates:
- Statistical calculations for clinical trials
- Real-time web-based analysis
- SAS code generation for validation
- Modern web application architecture
- Production-ready code patterns

## 🚧 Next Steps

This demo shows the concept. The full application would include:
- ANCOVA analysis for continuous endpoints
- Survival analysis (Kaplan-Meier, Cox regression)
- MMRM for longitudinal data
- Advanced statistical methods
- Database integration
- User authentication
- Export to multiple formats
- Audit trails and version control
