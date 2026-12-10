// =============================================================================
// RESUMO_BASE  ·  the "RESUMO" Excel table (Enable load = OFF)
// -----------------------------------------------------------------------------
// EN: Summary table kept by the business. Used by ITR_RESUMO_VTN to add the
//     properties that exist only in the summary and not in the declaration.
// =============================================================================
let
    Fonte = Excel.Workbook(File.Contents(CaminhoArquivo), true, true),
    Tabela = Table.SelectRows(Fonte, each [Kind] = "Table" and [Name] = "RESUMO"){0}[Data]
in
    Tabela
