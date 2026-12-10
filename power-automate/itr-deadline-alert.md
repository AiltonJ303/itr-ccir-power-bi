# ITR deadline alert · Power Automate

A scheduled flow that emails the team **only the properties whose ITR is still unpaid**, every Monday during the tax filing window (Aug 10 – Sep 30).

> 🇧🇷 Fluxo agendado que envia por e-mail **só os imóveis com ITR ainda não pago**, toda segunda-feira dentro da janela do prazo (10/08 a 30/09).

---

## 1. The idea that unlocked it: the deadline is not in the data

The first assumption was that the alert was impossible, because the spreadsheet has **no date column**. But the ITR deadline is the same for every property: it is set once a year by the Federal Revenue. A single date for everyone is not a property attribute, it is a **calendar** attribute.

> **Analogy:** an HR file stores each employee's birthday, because it is different for each person. Christmas is not in anyone's file: it is one date on the calendar. Looking for the ITR deadline inside the property list is like opening John's file to find out when Christmas is.

So the trigger is **the clock, not the data**: a weekly recurrence that compares today's date with the filing window.

## 2. Why Excel Online and not Power BI

A previous attempt read the data from the Power BI dataset, and it got blocked: the DAX query API was disabled at tenant level. The **Excel Online (Business)** connector reads the same spreadsheet with the SharePoint permission the team already has. The blocker disappears by taking another road, not by asking for an exception.

## 3. The business rule

| VALOR &lt;year&gt; | CHAMADO &lt;year&gt; | What it really means | In the alert? |
|---|---|---|---|
| filled | filled | Paid and logged | no |
| filled | empty | Paid, ticket not logged | no |
| empty | filled | Ticket open, waiting for payment | **yes** |
| empty | empty | Not paid, no request | **yes** |

**Only the value column decides.** The ticket (CHAMADO) is shown in the email as information, never used as a filter: a rule that depends on a manual note fails silently.

Extra filter: only `SITUAÇÃO = REGULAR`. A property with no registration (`IRREGULAR`) will never have a value; without this filter it would show as "pending" forever.

> ⚠️ **The zero that looks empty.** Cells in accounting format display `R$ -` when the value is zero. To the eye it is empty; to the connector it is `0`. The filter treats `''`, `'0'`, `'-'` and `'R$ -'` as the same thing.

## 4. The flow (11 actions)

| # | Action | Configuration |
|---|---|---|
| 1 | **Recurrence** | Weekly · Monday · 08:00 · (UTC-03:00) Brasília |
| 2 | **Compose** `AnoAtual` | `formatDateTime(convertFromUtc(utcNow(),'E. South America Standard Time'),'yyyy')` |
| 3 | **Compose** `ColunaValor` | `concat('VALOR ', outputs('AnoAtual'))` |
| 4 | **Compose** `ColunaChamado` | `concat('CHAMADO ', outputs('AnoAtual'))` |
| 5 | **Compose** `DiasRestantes` | `div(sub(ticks(concat(outputs('AnoAtual'),'-09-30')), ticks(startOfDay(utcNow()))), 864000000000)` |
| 6 | **Condition** · filing window | `and(greaterOrEquals(formatDateTime(utcNow(),'MMdd'),'0810'), lessOrEquals(formatDateTime(utcNow(),'MMdd'),'0930'))` |
| 7 | **List rows present in a table** | table `tbl_ITR` · **pagination ON** (otherwise only the first 256 rows) |
| 8 | **Filter array** | value column empty/zero **and** `SITUAÇÃO = REGULAR` |
| 9 | **Condition** · safety check | `contains(string(first(body('List_rows_present_in_a_table')?['value'])), outputs('ColunaValor'))` |
| 10 | **Create HTML table** | IMÓVEL · CIDADE/UF · NIRF · MATRÍCULA · CHAMADO · RESPONSÁVEL |
| 11 | **Send an email (V2)** | "yes" branch: the pending list · "no" branch: a technical email |

`864000000000` = number of ticks in one day (1 tick = 100 nanoseconds).

## 5. Two choices that make the flow outlive its author

The requirement was explicit: *if I leave the company, nobody will maintain this*. That defined two design choices.

**Dynamic column name (step 3).** In 2027 the flow looks for `VALOR 2027` by itself. No yearly edit.

**Column existence check (step 9).** If the year's column does not exist yet, the flow sends a technical email with the fix written inside it. The check asks *"does the column exist?"*, not *"is everyone pending?"*. Mixing the two would fire the technical alarm exactly in the first week of August, when it is normal that nobody has paid yet.

> **Analogy:** the difference between a light bulb that burns out and goes dark, and one that burns out blinking. Both broke, but only one tells you.

## 6. Continuity (configuration, not code)

- Add **co-owners** to the flow. A flow with a single owner dies with that account.
- Use a **service account** for the Excel connection, if IT provides one.
- Send to an **Outlook group**, never to addresses typed by hand.
- Paste the documentation link in the **flow description**.

**Silent failures to watch:** renamed columns (empty fields in the email) and more than 256 rows without pagination (cut list). In both cases the flow keeps running and the number is wrong. Check it once a year, on the first Monday of August, against a manual filter in the spreadsheet.

## 7. Honest limit

The flow does not query the Federal Revenue and does not know whether the tax was paid. It reads what the team recorded in the spreadsheet, and nothing else. The alert is exactly as good as the spreadsheet.

Side effect by design: the email says *"if an item was already paid, please record the value and the ticket number in the spreadsheet to remove it from this list"*. A false positive becomes a way to improve the record.

---

### Try it with the fictitious data

`data/IMPOSTOS_FICTICIO.xlsx` has the `tbl_ITR` table with 10 regular properties without a 2026 value and 1 `IRREGULAR` property. Point step 7 to a copy of the file in your OneDrive and the email should list exactly those 10.
