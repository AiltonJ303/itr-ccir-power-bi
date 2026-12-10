// =============================================================================
// ITR_DETALHE_VTN  ·  declared x simulated, detail (2 rows per property)
// -----------------------------------------------------------------------------
// EN: Stacks every Excel TABLE whose name starts with "DECLARAÇÃO" (one per
//     year), so a new year's table enters with no code change. Each property has
//     a pair of rows: "ITR PAGO" (what was declared and paid) and, right below,
//     "ITR SIMULADO" (the same property recalculated with the reference
//     land value). A running counter that goes up on every "ITR PAGO" row
//     numbers the pairs, and Chave = Ano-Par links the two rows.
//     Rule this depends on: in the sheet, PAGO always comes before SIMULADO.
// PT: Empilha as tabelas DECLARAÇÃO... e numera os pares PAGO/SIMULADO.
//
// Analogy: like numbering pairs of socks coming out of the washing machine.
// Every time a left sock (PAGO) shows up, you start a new pair number; the next
// sock (SIMULADO) gets the same number.
// =============================================================================
let
    Fonte = Excel.Workbook(File.Contents(CaminhoArquivo), true, true),

    // only the tables whose name starts with DECLARAÇÃO
    Tabelas = Table.SelectRows(Fonte,
        each [Kind] = "Table" and Text.StartsWith(Text.Upper([Name]), "DECLARAÇÃO")),

    Junto = Table.Combine(Tabelas[Data]),

    Cheias = Table.SelectRows(Junto,
        each [ID] <> null and Text.Trim(Text.From([ID])) <> ""),

    Renomeado = Table.RenameColumns(Cheias, {
        {"ID", "Tipo"}, {"Nome da Fazenda", "Fazenda"}, {"Metragem HA", "Área ha"},
        {"Valor HA/Terra Nua (R$)", "Valor ha"}, {"Valor Total Terra Nua (R$)", "VTN"},
        {"Área Tributável HA", "Área Tributável ha"}, {"ITR Devido (R$)", "ITR Devido"}},
        MissingField.Ignore),

    // collapses repeated spaces
    Limpa = (t as any) as nullable text =>
        if t = null then null
        else Text.Combine(
            List.Select(Text.Split(Text.Trim(Text.From(t)), " "), each _ <> ""), " "),

    ParaNumero = (v as any) as nullable number =>
        if v = null then null
        else if v is number then v
        else try Number.FromText(Text.From(v), "pt-BR") otherwise null,

    Textos = Table.TransformColumns(Renomeado, {
        {"Tipo", each Text.Upper(Limpa(_)), type text}, {"Fazenda", Limpa, type text},
        {"Matrícula", Limpa, type text}, {"Cidade", Limpa, type text}, {"UF", Limpa, type text}}),

    Numeros = Table.TransformColumns(Textos, {
        {"Área ha", ParaNumero, type number}, {"Valor ha", ParaNumero, type number},
        {"VTN", ParaNumero, type number}, {"Área Tributável ha", ParaNumero, type number},
        {"VTN Tributável", ParaNumero, type number}, {"Alíquota", ParaNumero, type number},
        {"ITR Devido", ParaNumero, type number},
        {"ITR Oficial (BASE_ITR_OFICIAL)", ParaNumero, type number},
        {"Ano", ParaNumero, Int64.Type}}, null, MissingField.Ignore),

    // pair numbering: a new property on every "ITR PAGO"
    Marca = List.Transform(Table.Column(Numeros, "Tipo"),
        each if _ = "ITR PAGO" then 1 else 0),
    Acumulado = List.Skip(List.Accumulate(Marca, {0}, (s, c) => s & {List.Last(s) + c})),

    ComIdx = Table.AddIndexColumn(Numeros, "Idx", 0, 1, Int64.Type),
    ComPar = Table.AddColumn(ComIdx, "Par", each Acumulado{[Idx]}, Int64.Type),
    ComChave = Table.AddColumn(ComPar, "Chave",
        each Text.From([Ano]) & "-" & Text.From([Par]), type text),

    Final = Table.RemoveColumns(ComChave, {"Idx"})
in
    Final
