// =============================================================================
// BASE_ITR  ·  staging query (Enable load = OFF)
// -----------------------------------------------------------------------------
// EN: Reads the BASE_ITR_OFICIAL sheet ONCE. Every ITR query (DIM_IMOVEL_ITR,
//     FATO_ITR, DIM_EMPRESA_ITR) references this one instead of opening the
//     file again: 4 downloads of the source per refresh became 1.
//     Removes the "VALORES TOTAIS" row and rows without an owner.
// PT: Consulta de staging. Lê a aba uma única vez; as outras consultas do ITR
//     partem daqui. Remove a linha de totais e linhas sem proprietário.
// Note: reads the SHEET (Kind = "Sheet"); renaming the tab breaks the query.
// =============================================================================
let
    Fonte = Excel.Workbook(File.Contents(CaminhoArquivo), null, true),
    // Production version:
    // Fonte = Excel.Workbook(Web.Contents("<SharePoint URL>/IMPOSTOS_OFICIAL.xlsx"), null, true),

    BASE_ITR_OFICIAL_Sheet =
        Fonte{[Item = "BASE_ITR_OFICIAL", Kind = "Sheet"]}[Data],

    #"Cabeçalhos Promovidos" =
        Table.PromoteHeaders(BASE_ITR_OFICIAL_Sheet, [PromoteAllScalars = true]),

    #"Linha de Totais Removida" =
        Table.SelectRows(
            #"Cabeçalhos Promovidos",
            each [PROPRIETÁRIO REAL] <> null
                and [PROPRIETÁRIO REAL] <> "VALORES TOTAIS"
        )
in
    #"Linha de Totais Removida"
