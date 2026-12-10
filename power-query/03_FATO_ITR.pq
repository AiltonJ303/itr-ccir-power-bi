// =============================================================================
// FATO_ITR  ·  fact table (1 row = 1 property x 1 year x 1 tax amount)
// -----------------------------------------------------------------------------
// EN: The source has one column per year (VALOR 2016 ... VALOR 2026), the
//     "wide" format. UNPIVOT turns those 11 columns into rows (Year | Value),
//     the "long" format a fact table needs. Then the surrogate key is brought
//     from DIM_IMOVEL_ITR by matching IMÓVEL + NIRF (NIRF alone fails when it
//     is blank).
// PT: Despivota as colunas VALOR 20XX e traz a chave ID_IMOVEL_ITR da dimensão.
//
// Analogy: unpivoting is standing a "lying down" spreadsheet up. Instead of 11
// value columns side by side, you get two columns (Ano, Valor_ITR) and one row
// per combination. That is what lets the report filter by year.
//
// Yearly rollover: add "VALOR 2027" to the two lists below.
// =============================================================================
let
    Origem = BASE_ITR,

    #"Colunas Necessárias" =
        Table.SelectColumns(
            Origem,
            {
                "NIRF", "IMÓVEL",
                "VALOR 2016", "VALOR 2017", "VALOR 2018", "VALOR 2019",
                "VALOR 2020", "VALOR 2021", "VALOR 2022", "VALOR 2023",
                "VALOR 2024", "VALOR 2025", "VALOR 2026"
            },
            MissingField.UseNull
        ),

    #"Tipo Alterado" =
        Table.TransformColumnTypes(#"Colunas Necessárias", {
            {"NIRF", type text}, {"IMÓVEL", type text},
            {"VALOR 2016", type number}, {"VALOR 2017", type number},
            {"VALOR 2018", type number}, {"VALOR 2019", type number},
            {"VALOR 2020", type number}, {"VALOR 2021", type number},
            {"VALOR 2022", type number}, {"VALOR 2023", type number},
            {"VALOR 2024", type number}, {"VALOR 2025", type number},
            {"VALOR 2026", type number}
        }),

    #"NIRF Ajustado" =
        Table.TransformColumns(#"Tipo Alterado",
            {{"NIRF", each if _ = "-" then null else _, type text}}),

    // --- unpivot: VALOR 20XX columns become rows (Ano / Valor_ITR) ---
    #"Colunas Não Dinâmicas" =
        Table.UnpivotOtherColumns(#"NIRF Ajustado",
            {"NIRF", "IMÓVEL"}, "Ano_Texto", "Valor_ITR"),

    #"Ano Extraído" =
        Table.TransformColumns(#"Colunas Não Dinâmicas",
            {{"Ano_Texto", each Number.FromText(Text.AfterDelimiter(_, " ")), Int64.Type}}),

    #"Colunas Renomeadas" =
        Table.RenameColumns(#"Ano Extraído",
            {{"Ano_Texto", "Ano"}, {"IMÓVEL", "Imovel_Origem"}}),

    // "-" typed in a value cell becomes an error on the number type: drop it
    #"Erros Removidos" =
        Table.RemoveRowsWithErrors(#"Colunas Renomeadas", {"Valor_ITR"}),

    #"Linhas Válidas" =
        Table.SelectRows(#"Erros Removidos", each [Imovel_Origem] <> null),

    // --- brings the surrogate key ID_IMOVEL_ITR, matching IMÓVEL + NIRF ---
    #"Mesclagem com DIM_IMOVEL_ITR" =
        Table.NestedJoin(
            #"Linhas Válidas", {"Imovel_Origem", "NIRF"},
            DIM_IMOVEL_ITR, {"IMÓVEL", "NIRF"},
            "DimImovel", JoinKind.LeftOuter
        ),

    #"ID_IMOVEL_ITR Expandido" =
        Table.ExpandTableColumn(#"Mesclagem com DIM_IMOVEL_ITR",
            "DimImovel", {"ID_IMOVEL_ITR"}, {"ID_IMOVEL_ITR"}),

    #"Colunas Finais" =
        Table.SelectColumns(#"ID_IMOVEL_ITR Expandido",
            {"ID_IMOVEL_ITR", "Ano", "Valor_ITR"})
in
    #"Colunas Finais"
