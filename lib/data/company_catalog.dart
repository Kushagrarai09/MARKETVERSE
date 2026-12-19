import '../engine/market_simulation.dart';

const companyCatalog = <CompanyConfig>[
  CompanyConfig(symbol:'NOVA',name:'Nova Technologies',sector:'Technology',initialPrice:250,beta:1.35,annualVolatility:.42,earningsGrowth:.18,profitability:.16,debtRisk:.12),
  CompanyConfig(symbol:'CYBR',name:'CyberCore',sector:'Cybersecurity',initialPrice:180,beta:1.25,annualVolatility:.38,earningsGrowth:.16,profitability:.14,debtRisk:.10),
  CompanyConfig(symbol:'SOFT',name:'SoftSphere',sector:'Software',initialPrice:135,beta:1.10,annualVolatility:.30,earningsGrowth:.12,profitability:.20,debtRisk:.08),
  CompanyConfig(symbol:'CHIP',name:'ChipWorks',sector:'Semiconductors',initialPrice:320,beta:1.55,annualVolatility:.50,earningsGrowth:.20,profitability:.18,debtRisk:.18),
  CompanyConfig(symbol:'SILX',name:'SiliconX',sector:'Semiconductors',initialPrice:210,beta:1.45,annualVolatility:.46,earningsGrowth:.17,profitability:.16,debtRisk:.15),
  CompanyConfig(symbol:'MEDX',name:'Medix Global',sector:'Healthcare',initialPrice:145,beta:.85,annualVolatility:.24,earningsGrowth:.09,profitability:.15,debtRisk:.20),
  CompanyConfig(symbol:'GENX',name:'GeneX Labs',sector:'Biotechnology',initialPrice:95,beta:1.65,annualVolatility:.62,earningsGrowth:.22,profitability:.04,debtRisk:.32),
  CompanyConfig(symbol:'APEX',name:'Apex Financial',sector:'Financials',initialPrice:110,beta:1.05,annualVolatility:.28,earningsGrowth:.08,profitability:.13,debtRisk:.36),
  CompanyConfig(symbol:'CRED',name:'CreditOne Group',sector:'Financials',initialPrice:75,beta:1.20,annualVolatility:.34,earningsGrowth:.10,profitability:.11,debtRisk:.48),
  CompanyConfig(symbol:'VOLT',name:'Volt Energy',sector:'Energy',initialPrice:90,beta:1.12,annualVolatility:.35,earningsGrowth:.10,profitability:.12,debtRisk:.30),
  CompanyConfig(symbol:'PETR',name:'PetroNova',sector:'Energy',initialPrice:125,beta:1.08,annualVolatility:.31,earningsGrowth:.07,profitability:.17,debtRisk:.28),
  CompanyConfig(symbol:'MOTR',name:'MotorWorks',sector:'Automotive',initialPrice:220,beta:1.18,annualVolatility:.36,earningsGrowth:.09,profitability:.11,debtRisk:.35),
  CompanyConfig(symbol:'EVRY',name:'EveryDrive',sector:'Electric Vehicles',initialPrice:85,beta:1.70,annualVolatility:.58,earningsGrowth:.19,profitability:.02,debtRisk:.42),
  CompanyConfig(symbol:'FRESH',name:'FreshMart',sector:'Consumer Staples',initialPrice:65,beta:.62,annualVolatility:.17,earningsGrowth:.06,profitability:.14,debtRisk:.15),
  CompanyConfig(symbol:'LUXE',name:'Luxe Brands',sector:'Consumer Discretionary',initialPrice:175,beta:1.12,annualVolatility:.29,earningsGrowth:.08,profitability:.19,debtRisk:.12),
  CompanyConfig(symbol:'AERO',name:'AeroDynamics',sector:'Aerospace',initialPrice:290,beta:1.22,annualVolatility:.33,earningsGrowth:.11,profitability:.13,debtRisk:.24),
  CompanyConfig(symbol:'BUIL',name:'BuildCore',sector:'Industrials',initialPrice:120,beta:1.00,annualVolatility:.25,earningsGrowth:.07,profitability:.12,debtRisk:.29),
  CompanyConfig(symbol:'LINK',name:'LinkWave',sector:'Telecommunications',initialPrice:80,beta:.78,annualVolatility:.21,earningsGrowth:.05,profitability:.16,debtRisk:.38),
  CompanyConfig(symbol:'MINE',name:'MineralX',sector:'Materials',initialPrice:105,beta:1.16,annualVolatility:.34,earningsGrowth:.08,profitability:.10,debtRisk:.31),
  CompanyConfig(symbol:'GRID',name:'GridPower',sector:'Utilities',initialPrice:70,beta:.55,annualVolatility:.15,earningsGrowth:.04,profitability:.14,debtRisk:.40,dividendYield:.025),
];