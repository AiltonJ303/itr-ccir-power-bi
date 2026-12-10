# Data model

Star schema: each fact table sits in the middle and the dimensions connect only to it, never to each other.

> **Analogy:** a bicycle wheel. The hub is the fact table (the tax amounts, year by year) and each spoke is a dimension (the property, the year). Every spoke connects only to the hub. When you filter by owner, the filter travels down its spoke to the hub and affects only the right values.

```mermaid
erDiagram
    DIM_CALENDARIO_ITR ||--o{ FATO_ITR : "Ano"
    DIM_IMOVEL_ITR ||--o{ FATO_ITR : "ID_IMOVEL_ITR"
    DIM_IMOVEL_CCIR ||--o{ FATO_CCIR_VALORES : "ID_IMOVEL_CCIR"

    DIM_IMOVEL_ITR {
        int ID_IMOVEL_ITR PK "surrogate key"
        text NIRF "natural key, can be blank"
        text IMOVEL
        text PROPRIETARIO_REAL
        text PAGADORA
        text Cidade
        text UF
        text CONSIDERAR_ITR "SIM / NAO"
    }
    FATO_ITR {
        int ID_IMOVEL_ITR FK
        int Ano FK
        number Valor_ITR
    }
    DIM_CALENDARIO_ITR {
        int Ano PK "2016-2026"
    }
    DIM_IMOVEL_CCIR {
        text ID_IMOVEL_CCIR PK "rural code or composite key"
        text IMOVEL
        text PROPRIETARIA_REAL
        text MUNICIPIO
        text UF
        number AREA_HA
    }
    FATO_CCIR_VALORES {
        text ID_IMOVEL_CCIR FK
        int Ano
        date Data_Ano
        number VALOR_PAGO_CCIR
    }
```

## Tables

| Table | Role | Grain (what one row is) |
|---|---|---|
| `FATO_ITR` | Fact | 1 property × 1 year × ITR amount |
| `DIM_IMOVEL_ITR` | Dimension | 1 property (ITR) |
| `DIM_CALENDARIO_ITR` | Dimension | 1 year (2016–2026) |
| `DIM_EMPRESA_ITR` | Support (no relationship) | 1 company × CNPJ, in up to 3 roles |
| `FATO_CCIR_VALORES` | Fact | 1 property × 1 year × CCIR amount paid |
| `DIM_IMOVEL_CCIR` | Dimension | 1 property (CCIR) |
| `ITR_RESUMO_VTN` | Fact (own page) | 1 property × year, declared vs. simulated |
| `FATO_FISCALIZACAO` | Fact (own page) | 1 tax audit notice |
| `_Tabela_Cotas_ITR` | Calculated table | 1 installment due date |
| `BASE_ITR`, `BASE_CCIR_OFICIAL`, `RESUMO_BASE` | Staging (not loaded) | raw sheet / table |

## Design decisions

**Surrogate keys.** The natural key of an ITR property (NIRF) is blank for some properties. Power BI does not accept blanks on the "1" side of a 1:* relationship, and the old model was silently dropping those properties. `ID_IMOVEL_ITR` is a row index created in Power Query: never blank. For CCIR, `ID_IMOVEL_CCIR` is the rural property code, or a composite `MATRÍCULA|IMÓVEL|MUNICÍPIO|UF` when the code is missing.

**Staging queries.** `BASE_ITR` and `BASE_CCIR_OFICIAL` read the source once and are not loaded into the model. Every other query references them. Before this, four queries downloaded the same file on each refresh.

**A company in three roles.** In the ITR base, one company can be the owner, the payer and the registered company, and not always the same one. `DIM_EMPRESA_ITR` is kept as a lookup table instead of a filtering dimension, so the model never has to pick which role "wins".

**Separate pages for separate questions.** `ITR_RESUMO_VTN` (declared vs. simulated) and `FATO_FISCALIZACAO` (tax audits) answer different questions from the yearly totals, and each one feeds its own report page.
