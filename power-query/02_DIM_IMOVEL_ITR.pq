// =============================================================================
// DIM_IMOVEL_ITR  ·  property dimension (1 row per property)
// -----------------------------------------------------------------------------
// EN: - Cleans text columns: blank and "-" become null, names are trimmed and
//       upper-cased.
//     - Creates the SURROGATE KEY ID_IMOVEL_ITR (row index). The natural key
//       (NIRF) is blank for 4 properties, and Power BI does not accept blanks
//       on the "1" side of a 1:* relationship. Without this key those
//       properties were silently dropped from the model.
//     - Flags CONSIDERAR ITR = "NÃO" for third-party, sold and urban
//       properties (they stay in the table but are excluded from the count).
// PT: Limpeza de textos, chave substituta ID_IMOVEL_ITR e a flag CONSIDERAR ITR.
//
// Analogy: the NIRF is like identifying an employee by name (it repeats, has
// typos, is sometimes missing). The surrogate key is the badge number handed
// out on day one: it is never blank.
// =============================================================================
let
    Origem = BASE_ITR,

    #"Colunas Necessárias" =
        Table.SelectColumns(
            Origem,
            {
                "PROPRIETÁRIO REAL", "PAGADORA", "ESTAB", "MATRÍCULA",
                "NIRF", "IMÓVEL", "CIDADE", "UF",
                "ÁREA CADASTRADA", "EMPRESA CADASTRADA"
            },
            MissingField.UseNull
        ),

    #"Tipo Alterado" =
        Table.TransformColumnTypes(#"Colunas Necessárias", {
            {"PROPRIETÁRIO REAL", type text}, {"PAGADORA", type text},
            {"ESTAB", type any}, {"MATRÍCULA", type text}, {"NIRF", type text},
            {"IMÓVEL", type text}, {"CIDADE", type text}, {"UF", type text},
            {"ÁREA CADASTRADA", type any}, {"EMPRESA CADASTRADA", type text}
            // "ÁREA CADASTRADA" stays type any here: the safe numeric
            // conversion happens in the next step, after handling "-"
        }),

    #"Valores Limpos" =
        Table.TransformColumns(#"Tipo Alterado", {
            {"PROPRIETÁRIO REAL", each if _ = null then null
                else if Text.Trim(_) = "" then null
                else if Text.Trim(_) = "-" then null
                else Text.Upper(Text.Trim(_)), type text},
            {"PAGADORA", each if _ = null then null
                else if Text.Trim(_) = "" then null
                else if Text.Trim(_) = "-" then null
                else Text.Upper(Text.Trim(_)), type text},
            {"NIRF", each if _ = null then null
                else if Text.Trim(_) = "" then null
                else if Text.Trim(_) = "-" then null
                else Text.Trim(_), type text},
            {"MATRÍCULA", each if _ = null then null
                else if Text.Trim(_) = "" then null
                else if Text.Trim(_) = "-" then null
                else Text.Trim(_), type text},
            {"EMPRESA CADASTRADA", each if _ = null then null
                else if Text.Trim(_) = "" then null
                else if Text.Trim(_) = "-" then null
                else Text.Upper(Text.Trim(_)), type text},
            {"ESTAB", each if _ = null then null
                else if _ = "-" then null
                else _, type any},
            {"ÁREA CADASTRADA", each
                if _ = null then null
                else if Text.From(_) = "" then null
                else if Text.From(_) = "-" then null
                else try Number.Round(Number.From(_), 4) otherwise null,
                type number}
        }),

    #"Colunas Renomeadas" =
        Table.RenameColumns(#"Valores Limpos",
            {{"CIDADE", "Cidade"}, {"ÁREA CADASTRADA", "Área (ha)"}}),

    // City typed as an abbreviation in some rows
    #"Cidade Padronizada" =
        Table.ReplaceValue(#"Colunas Renomeadas",
            "SJV", "SÃO JOSÉ DO VALE", Replacer.ReplaceText, {"Cidade"}),

    // --- surrogate key: one unique number per property ---
    #"ID_IMOVEL_ITR Adicionado" =
        Table.AddIndexColumn(#"Cidade Padronizada", "ID_IMOVEL_ITR", 1, 1, Int64.Type),

    #"Colunas Reordenadas" =
        Table.ReorderColumns(#"ID_IMOVEL_ITR Adicionado", {
            "ID_IMOVEL_ITR", "PROPRIETÁRIO REAL", "PAGADORA", "ESTAB",
            "MATRÍCULA", "NIRF", "IMÓVEL", "Cidade", "UF",
            "Área (ha)", "EMPRESA CADASTRADA"
        }),

    // Properties that exist in the base but must not be counted.
    // (Fictitious NIRFs - the real list was replaced.)
    // Known debt: a fixed list in code. The better design is a column in the
    // source spreadsheet, so the business can maintain it without touching M.
    #"Considerar ITR" =
        Table.AddColumn(
            #"Colunas Reordenadas",
            "CONSIDERAR ITR",
            each if List.Contains(
                {
                    // --- TERCEIROS (third-party) ---
                    "1.111.111-1", "1.111.112-2", "1.111.113-3",
                    // --- VENDIDOS (sold) ---
                    "2.222.221-1", "2.222.222-2",
                    // --- URBANO / DESCARACTERIZADO (now pays urban tax) ---
                    "3.333.331-1", "3.333.332-2", "3.333.333-3",
                    "3.333.334-4", "3.333.335-5"
                },
                [NIRF]
            )
            then "NÃO"
            else "SIM",
            type text
        )
in
    #"Considerar ITR"
