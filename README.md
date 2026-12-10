# Rural Land Tax Analytics · ITR & CCIR (Power BI)

End-to-end Power BI solution built for the Real Estate business unit of a Brazilian group to manage two rural land taxes: **ITR** (rural property tax) and **CCIR** (rural property registration fee).

![Power BI](https://img.shields.io/badge/Power%20BI-F2C811?logo=powerbi&logoColor=black)
![Power Query](https://img.shields.io/badge/Power%20Query%20(M)-217346)
![DAX](https://img.shields.io/badge/DAX-52%20measures-0B5394)
![Power Automate](https://img.shields.io/badge/Power%20Automate-0066FF?logo=powerautomate&logoColor=white)

> 🔒 **Confidentiality.** This is a real project. All data in this repository is **fictitious**: the spreadsheet in [`/data`](data) has the same structure as the original source, with invented names, IDs and values. Screenshots have every value and sensitive field hidden.

---

## The problem

Eleven years of tax data (2016–2026) for 114 rural properties lived in spreadsheets: one column or tab per year, different layouts, numbers typed in many ways. Simple questions took hours:

1. **How much do we pay?** By year, company, property and city.
2. **Who is already paid and who is still pending** this year?
3. **Is the number right?** Does the report match the source, or is it losing rows silently?
4. **Is the deadline coming?** Without depending on someone remembering.

The previous Power BI model also had structural issues: no relationship between values and properties, and properties without a tax ID (NIRF) being dropped without any warning.

## The solution

```mermaid
flowchart LR
    A[("Excel on SharePoint<br/>ITR · CCIR · audits ·<br/>declared vs simulated")] --> B["Power Query (M)<br/>staging + cleaning +<br/>unpivot + surrogate keys"]
    B --> C["Star schema<br/>facts + dimensions"]
    C --> D["DAX<br/>52 measures"]
    D --> E["Power BI report<br/>KPIs · audits · maps ·<br/>declared vs simulated"]
    A --> F["Power Automate<br/>weekly deadline alert"]
    F --> G["Email with<br/>unpaid properties only"]
```

| Layer | What was built |
|---|---|
| **ETL** · [`/power-query`](power-query) | 13 queries. Staging queries read each source once; yearly columns are unpivoted into fact tables; a custom function cleans values typed as `"R$ 1.234,56"`, `"-"`, `"APROVADO"` or with non-breaking spaces; columns of a hand-edited sheet are found by **naming rules**; farm names with typos are unified with **Levenshtein distance**. |
| **Model** · [`/docs/data-model.md`](docs/data-model.md) | Star schema with **surrogate keys** (`ID_IMOVEL_ITR`, `ID_IMOVEL_CCIR`), a year calendar and separate facts for ITR, CCIR, tax audits and declared vs. simulated values. |
| **DAX** · [`/dax`](dax) | 52 measures: year-over-year growth with arrows and colors, days to the next due date, installment status, share of total, declared vs. simulated, and the texts of tooltips and the property history page. |
| **Automation** · [`/power-automate`](power-automate/itr-deadline-alert.md) | Weekly flow that emails **only the unpaid properties** during the filing window. The year's column name is built dynamically, so it keeps working in 2027 with no edits. |

## Results

| | Before | After |
|---|---|---|
| Source reads per refresh (ITR) | 4 independent queries | 1 staging query → **−75%** |
| Properties in the model | 110 (4 dropped: blank key) | **114** |
| Relationships in the ITR module | 0 | star schema |
| Report vs. source spreadsheet | never checked | **reconciled to the cent, year by year** |
| Knowing who is pending | manual filter in the spreadsheet | **automatic weekly email** |
| New year (2027) | edit several queries | CCIR, audits and alert pick it up by themselves; ITR needs 2 list edits (documented) |

*About the −75%: (4 − 1) ÷ 4 = 0.75. It is fewer downloads of the source and fewer places to maintain, not "75% faster": refresh time also depends on transformation and load.*

## Screenshots

| | |
|---|---|
| ![Home](images/01_home.png) | ![Data model](images/02_data_model.png) |
| ![ITR KPIs](images/03_itr_kpis.png) | ![Tax audits](images/04_tax_audits.png) |
| ![Territorial analysis](images/05_territorial_analysis.png) | ![Property map](images/06_property_map.png) |
| ![CCIR by state](images/07_ccir_by_state.png) | ![CCIR KPIs](images/08_ccir_kpis.png) |

## ETL highlights

**Unpivot (wide → long).** The source has one column per year (`VALOR 2016` … `VALOR 2026`). Unpivoting turns them into two columns, `Ano | Valor`, with one row per property and year. That is what lets the report filter by year. → [`03_FATO_ITR.pq`](power-query/03_FATO_ITR.pq)

**Surrogate key.** The tax ID (NIRF) is blank for some properties, and Power BI rejects blanks on the "1" side of a relationship. A row-index key that is never blank brought back 4 properties the old model was dropping. → [`02_DIM_IMOVEL_ITR.pq`](power-query/02_DIM_IMOVEL_ITR.pq)

**Dirty values.** One function, `LimparValor`, handles every way a payment was typed: number, pt-BR text with comma, currency symbol, non-breaking space, `"-"`, `"APROVADO"`, and ticket numbers typed in the value cell. → [`07_FATO_CCIR_VALORES.pq`](power-query/07_FATO_CCIR_VALORES.pq)

**A sheet edited by hand.** The audit sheet changes: columns move, names have typos. Each output column is found by a naming rule, and farm names are unified when they are 1–2 keystrokes apart (Levenshtein), except when the final numeral differs (`SANTA LUZIA I` ≠ `SANTA LUZIA II`). → [`12_FATO_FISCALIZACAO.pq`](power-query/12_FATO_FISCALIZACAO.pq)

**Pairs of rows.** In the declared vs. simulated sheet each property has a "PAGO" row followed by a "SIMULADO" row. A running counter numbers the pairs, and each property gets a status (`OK`, `Conferir dados`, `Sem VTN de referência`…) so only comparable rows are compared. → [`09_ITR_DETALHE_VTN.pq`](power-query/09_ITR_DETALHE_VTN.pq), [`11_ITR_RESUMO_VTN.pq`](power-query/11_ITR_RESUMO_VTN.pq)

## Repository structure

```
├── data/
│   ├── IMPOSTOS_FICTICIO.xlsx        fictitious source: same structure, 60 invented properties
│   └── gerar_planilha_ficticia.py    script that generated it
├── power-query/                      13 M queries + the file path parameter
├── dax/                              52 measures, 1 calculated table, 2 calculated columns
├── power-automate/                   deadline alert: rule, 11 actions, expressions
├── docs/data-model.md                star schema and design decisions
└── images/                           report screenshots (values hidden)
```

## How to reproduce

1. Download [`data/IMPOSTOS_FICTICIO.xlsx`](data/IMPOSTOS_FICTICIO.xlsx).
2. In Power BI Desktop: **Transform data → Manage Parameters → New Parameter** named `CaminhoArquivo` (text) with the full path of the file.
3. Create a **Blank Query** for each file in [`/power-query`](power-query) (in numeric order), open the **Advanced Editor** and paste the code. Name each query as its file (without the number). Disable load for `BASE_ITR`, `BASE_CCIR_OFICIAL` and `RESUMO_BASE`. Skip `POLIGONOS` (real coordinates are not published).
4. **Close & Apply**, then create the relationships listed in [`docs/data-model.md`](docs/data-model.md).
5. Create the calculated table, columns and measures from [`/dax`](dax).
6. Check: `[Total ITR]` with no filters must equal the sum of `VALOR 2016` … `VALOR 2026` in the spreadsheet.

The code keeps the original **Portuguese** names (tables, columns, steps), because that is how it runs in production. Every file starts with an English explanation.

## What I learned

- **Understand the business before writing code.** The key finding came from the data, not from Power BI: a filled `VALOR <year>` cell means **paid**. The ticket column is a manual note that is not always filled, so a rule based on it would fail silently.
- **The dangerous error is the one you don't see.** A filter that excludes instead of transforming, a blank key, a relationship nobody created: each one loses rows without a warning. Reconciling against the source, year by year, is the habit that reveals them.
- **Build for the person who comes after you.** Dynamic year columns, a flow that warns when it breaks, and documentation written for someone who never saw the project.

---

### 🇧🇷 Resumo em português

Solução completa em Power BI para o acompanhamento do **ITR** e do **CCIR** de um portfólio de imóveis rurais, desenvolvida para a área de Negócios Imobiliários de um grupo empresarial. Onze anos de dados que viviam em planilhas viraram um modelo estrela com chaves substitutas, 13 consultas de ETL no Power Query, 52 medidas DAX e um fluxo no Power Automate que avisa por e-mail só os imóveis ainda pendentes no prazo. O total do painel bate com a planilha de origem até os centavos, ano a ano.

Todos os dados deste repositório são **fictícios**: a planilha em `/data` tem a mesma estrutura da original, com nomes, documentos e valores inventados.

---

**Ailton José** · Data & BI Analyst
[LinkedIn](https://www.linkedin.com/in/ailton-jose-b830732b3) · [GitHub](https://github.com/AiltonJ303)
