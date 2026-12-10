// =============================================================================
// DIM_EMPRESA_ITR  ·  support table (no physical relationship)
// -----------------------------------------------------------------------------
// EN: The same company can appear in up to three roles on one row: owner
//     (PROPRIETÁRIO REAL), payer (PAGADORA) and registered company (EMPRESA
//     CADASTRADA). The three role columns are unpivoted into Papel | Empresa,
//     with the CNPJ (Brazilian company ID). It is used as a lookup table, not as
//     a filtering dimension, to avoid choosing which role "wins".
// PT: Uma empresa, três papéis. Tabela de apoio para consultar CNPJ por nome.
// =============================================================================
let
    Origem = BASE_ITR,

    #"Colunas Necessárias" =
        Table.SelectColumns(Origem,
            {"PROPRIETÁRIO REAL", "PAGADORA", "EMPRESA CADASTRADA", "CNPJ CADASTRO"},
            MissingField.UseNull),

    #"Tipo Alterado" =
        Table.TransformColumnTypes(#"Colunas Necessárias", {
            {"PROPRIETÁRIO REAL", type text}, {"PAGADORA", type text},
            {"EMPRESA CADASTRADA", type text}, {"CNPJ CADASTRO", type text}
        }),

    // --- unpivot the 3 roles into a single column ---
    #"Colunas Não Dinâmicas" =
        Table.UnpivotOtherColumns(#"Tipo Alterado",
            {"CNPJ CADASTRO"}, "Papel", "Empresa"),

    #"Valores Limpos" =
        Table.TransformColumns(#"Colunas Não Dinâmicas", {
            {"Empresa", each if _ = null then null
                else if Text.Trim(_) = "" then null
                else if Text.Trim(_) = "-" then null
                else Text.Trim(_), type text},
            {"CNPJ CADASTRO", each if _ = null then null
                else if Text.Trim(_) = "" then null
                else if Text.Trim(_) = "-" then null
                else Text.Trim(_), type text}
        }),

    #"Linhas Válidas" =
        Table.SelectRows(#"Valores Limpos",
            each [Empresa] <> null and [CNPJ CADASTRO] <> null),

    #"Duplicatas Removidas" =
        Table.Distinct(#"Linhas Válidas", {"Empresa", "CNPJ CADASTRO"}),

    #"Colunas Renomeadas" =
        Table.RenameColumns(#"Duplicatas Removidas", {{"CNPJ CADASTRO", "CNPJ"}})
in
    #"Colunas Renomeadas"
