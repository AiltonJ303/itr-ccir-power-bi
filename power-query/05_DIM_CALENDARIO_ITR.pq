// =============================================================================
// DIM_CALENDARIO_ITR  ·  year dimension (2016-2026)
// -----------------------------------------------------------------------------
// EN: The tax is annual, so the calendar grain is the year.
//     Yearly rollover: List.Numbers(2016, 11) -> List.Numbers(2016, 12).
// PT: Calendário anual. Na virada de ano, trocar 11 por 12.
// =============================================================================
let
    ListaDeAnos = List.Numbers(2016, 11),   // 2016, 2017 ... 2026

    Tabela = Table.FromList(
        ListaDeAnos, Splitter.SplitByNothing(), {"Ano"}
    ),

    #"Tipo Alterado" =
        Table.TransformColumnTypes(Tabela, {{"Ano", Int64.Type}}),

    #"Ordenado" = Table.Sort(#"Tipo Alterado", {{"Ano", Order.Ascending}})
in
    #"Ordenado"
