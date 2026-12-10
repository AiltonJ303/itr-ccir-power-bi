// =============================================================================
// BASE_CCIR_OFICIAL  ·  staging query for CCIR (Enable load = OFF)
// -----------------------------------------------------------------------------
// EN: Reads the BASE_CCIR_OFICIAL sheet once; DIM_IMOVEL_CCIR and
//     FATO_CCIR_VALORES reference it.
//     Public version note: the production query had an automatic "Changed
//     Type" step listing Column23 ... Column365 (empty columns of the sheet).
//     That step was fragile: if the sheet changed width, refresh failed with
//     "column not found". Here it was replaced by selecting the needed columns
//     by name (MissingField.UseNull) and leaving the typing to the queries
//     that use them, where the values are cleaned first.
// PT: Staging do CCIR. A etapa "Tipo Alterado" automática com Column23...365
//     foi trocada por uma seleção por nome, que não quebra se a aba mudar.
// =============================================================================
let
    Fonte = Excel.Workbook(File.Contents(CaminhoArquivo), null, true),

    BASE_CCIR_OFICIAL_Sheet =
        Fonte{[Item = "BASE_CCIR_OFICIAL", Kind = "Sheet"]}[Data],

    #"Cabeçalhos Promovidos" =
        Table.PromoteHeaders(BASE_CCIR_OFICIAL_Sheet, [PromoteAllScalars = true]),

    // Fixed columns + every column whose name starts with "VALOR " or
    // "CHAMADO " (so a new year enters without editing this query)
    ColunasFixas = {
        "PROPRIETÁRIA REAL", "EMPRESA PAGADORA", "ESTAB", "IMÓVEL", "ÁREA (HA)",
        "MATRÍCULA", "CÓDIGO DO IMÓVEL RURAL", "MUNICÍPIO", "UF",
        "EMPRESA CADASTRADA", "CNPJ CADASTRO", "NATUREZA JURÍDICA"
    },
    ColunasAno =
        List.Select(
            Table.ColumnNames(#"Cabeçalhos Promovidos"),
            each Text.StartsWith(_, "VALOR ") or Text.StartsWith(_, "CHAMADO ")
        ),

    #"Outras Colunas Removidas" =
        Table.SelectColumns(
            #"Cabeçalhos Promovidos",
            ColunasFixas & ColunasAno & {"OBSERVAÇÕES", "AÇÃO"},
            MissingField.UseNull
        )
in
    #"Outras Colunas Removidas"
