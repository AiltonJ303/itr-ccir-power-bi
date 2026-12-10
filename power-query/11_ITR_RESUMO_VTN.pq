// =============================================================================
// ITR_RESUMO_VTN  ·  declared x simulated, one row per property
// -----------------------------------------------------------------------------
// EN: Puts PAGO and SIMULADO side by side (full outer join on Chave) and labels
//     each property with a Status, so the report never compares apples with
//     oranges:
//       Sem linha SIMULADO   - no simulated row to compare with
//       Conferir dados       - names/areas differ between the two rows
//       Sem valor            - nothing declared and nothing simulated
//       Sem VTN de referência- no reference land value to simulate with
//       Área tributável zero - nothing taxable
//       OK                   - comparable
//     Only "comparable" rows feed the comparison measures. Economia (savings) =
//     Simulado - Declarado. Properties found only in RESUMO_BASE are appended
//     with Status "Só no RESUMO".
// PT: Junta PAGO x SIMULADO, classifica cada imóvel e calcula a economia.
// =============================================================================
let
    Detalhe = ITR_DETALHE_VTN,
    Pago = Table.SelectRows(Detalhe, each [Tipo] = "ITR PAGO"),
    Simulado = Table.SelectRows(Detalhe, each [Tipo] = "ITR SIMULADO"),

    PagoNomes = Table.RenameColumns(
        Table.SelectColumns(Pago, {"Chave", "Ano", "Fazenda", "Matrícula", "Cidade", "UF",
            "Área ha", "Valor ha", "VTN", "VTN Tributável", "ITR Devido", "Observações"}),
        {{"Valor ha", "Valor ha Declarado"}, {"VTN", "VTN Declarado"},
         {"VTN Tributável", "VTN Trib Declarado"}, {"ITR Devido", "ITR Declarado"}}),

    SimNomes = Table.RenameColumns(
        Table.SelectColumns(Simulado, {"Chave", "Fazenda", "Área ha", "Valor ha", "VTN",
            "VTN Tributável", "ITR Devido"}),
        {{"Fazenda", "Fazenda Simulado"}, {"Área ha", "Área ha Simulado"},
         {"Valor ha", "Valor ha Simulado"}, {"VTN", "VTN Simulado"},
         {"VTN Tributável", "VTN Trib Simulado"}, {"ITR Devido", "ITR Simulado"}}),

    Junta = Table.NestedJoin(PagoNomes, {"Chave"}, SimNomes, {"Chave"}, "S", JoinKind.FullOuter),

    Expande = Table.ExpandTableColumn(Junta, "S", {"Fazenda Simulado", "Área ha Simulado",
        "Valor ha Simulado", "VTN Simulado", "VTN Trib Simulado", "ITR Simulado"}),

    Status = Table.AddColumn(Expande, "Status", each
        if [Fazenda Simulado] = null then "Sem linha SIMULADO"
        else if [Fazenda] <> null and [Fazenda] <> [Fazenda Simulado] then "Conferir dados"
        else if ([Área ha Simulado] ?? 0) = 0 or ([VTN Simulado] ?? 0) = 0 then
            (if ([ITR Declarado] ?? 0) = 0 then "Sem valor" else "Sem VTN de referência")
        else if ([Valor ha Simulado] ?? 0) = 0 then "Sem VTN de referência"
        else if ([Área ha] ?? 0) <> ([Área ha Simulado] ?? 0)
            or ([VTN Trib Simulado] ?? 0) > ([VTN Simulado] ?? 0)
            or ([ITR Simulado] = null)
            then "Conferir dados"
        else if ([VTN Trib Simulado] ?? 0) = 0 then "Área tributável zero"
        else "OK", type text),

    Comparavel = Table.AddColumn(Status, "Comparável", each
        not List.Contains({"Sem linha SIMULADO", "Sem valor", "Sem VTN de referência"}, [Status]),
        type logical),

    Economia = Table.AddColumn(Comparavel, "Economia", each
        ([ITR Simulado] ?? 0) - ([ITR Declarado] ?? 0), type number),

    DeclaradoComp = Table.AddColumn(Economia, "ITR Declarado Comparável",
        each if [Comparável] then [ITR Declarado] else null, type number),
    SimuladoComp = Table.AddColumn(DeclaradoComp, "ITR Simulado Comparável",
        each if [Comparável] then [ITR Simulado] else null, type number),
    EconomiaComp = Table.AddColumn(SimuladoComp, "Economia Comparável",
        each if [Comparável] then [ITR Simulado] - [ITR Declarado] else null, type number),

    // ===== properties that exist only in RESUMO =====
    Limpa = (t as any) as nullable text =>
        if t = null then null
        else Text.Combine(
            List.Select(Text.Split(Text.Trim(Text.From(t)), " "), each _ <> ""), " "),

    ParaNumero = (v as any) as nullable number =>
        if v = null then null
        else if v is number then v
        else try Number.FromText(Text.From(v), "pt-BR") otherwise null,

    Resumo = Table.TransformColumns(RESUMO_BASE, {{"Nome da Fazenda", Limpa, type text}}),
    NomesDetalhe = List.Buffer(Table.Column(Detalhe, "Fazenda")),

    // only the ones NOT in the DECLARAÇÃO tables
    SoNoResumo = Table.SelectRows(Resumo,
        each [Nome da Fazenda] <> null and not List.Contains(NomesDetalhe, [Nome da Fazenda])),

    ExSel = Table.SelectColumns(SoNoResumo,
        {"Nome da Fazenda", "Matrícula", "Cidade", "UF", "Ano", "ITR Declarado"}),
    ExRen = Table.RenameColumns(ExSel, {{"Nome da Fazenda", "Fazenda"}}),
    ExTipos = Table.TransformColumns(ExRen, {
        {"Matrícula", Limpa, type text}, {"Cidade", Limpa, type text}, {"UF", Limpa, type text},
        {"Ano", ParaNumero, Int64.Type}, {"ITR Declarado", ParaNumero, type number}}),
    ExIdx = Table.AddIndexColumn(ExTipos, "N", 1, 1, Int64.Type),
    ExChave = Table.AddColumn(ExIdx, "Chave",
        each Text.From([Ano]) & "-R" & Text.From([N]), type text),
    ExStatus = Table.AddColumn(ExChave, "Status", each "Só no RESUMO", type text),
    ExComp = Table.AddColumn(ExStatus, "Comparável", each false, type logical),
    ExEco = Table.AddColumn(ExComp, "Economia", each 0 - ([ITR Declarado] ?? 0), type number),
    ExFinal = Table.RemoveColumns(ExEco, {"N"}),

    Resultado = Table.Combine({EconomiaComp, ExFinal})
in
    Resultado
