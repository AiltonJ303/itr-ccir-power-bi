// =============================================================================
// CaminhoArquivo  ·  Power Query parameter (Manage Parameters > New Parameter)
// -----------------------------------------------------------------------------
// EN: Full path to the source workbook. In production this was an Excel file on
//     SharePoint read with Web.Contents(<url>). In this public version every
//     query reads the fictitious workbook in /data through File.Contents, so the
//     project runs on any machine.
// PT: Caminho do arquivo de origem. Em produção era um Excel no SharePoint
//     (Web.Contents). Aqui todas as consultas leem a planilha fictícia de /data.
// =============================================================================
"C:\Projetos\itr-ccir-power-bi\data\IMPOSTOS_FICTICIO.xlsx"
    meta [IsParameterQuery = true, Type = "Text", IsParameterQueryRequired = true]
