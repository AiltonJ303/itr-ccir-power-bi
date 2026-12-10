// =============================================================================
// FATO_CCIR_VALORES  ·  fact table (1 row = 1 property x 1 year x amount paid)
// -----------------------------------------------------------------------------
// EN: - Key ID_IMOVEL_CCIR = rural property code; when it is missing, the
//       composite MATRÍCULA|IMÓVEL|MUNICÍPIO|UF (same rule as the dimension).
//     - Finds every "VALOR ..." column by itself, so VALOR 2027 enters with no
//       code change.
//     - LimparValor (custom function) converts the many ways a value was typed:
//       "R$ 1.234,56", non-breaking space (char 160), "-", "APROVADO",
//       pt-BR decimal comma or an actual number.
//     - Two ticket numbers typed in the 2022 value cells become null.
//     - Only null rows are removed: a real zero stays.
// PT: Chave do imóvel, colunas de ano dinâmicas, função de limpeza de valor.
// =============================================================================
let
    Fonte = BASE_CCIR_OFICIAL,

    // Removes empty rows and the sheet's total row
    #"Apenas Linhas de Imóveis" =
        Table.SelectRows(
            Fonte,
            each [IMÓVEL] <> null
                and Text.Trim(Text.From([IMÓVEL])) <> ""
        ),

    // Same key used in the dimension
    #"ID Imóvel Adicionado" =
        Table.AddColumn(
            #"Apenas Linhas de Imóveis",
            "ID_IMOVEL_CCIR",
            each
                let
                    Codigo =
                        if [#"CÓDIGO DO IMÓVEL RURAL"] = null then ""
                        else Text.Trim(Text.From([#"CÓDIGO DO IMÓVEL RURAL"])),
                    Matricula =
                        if [MATRÍCULA] = null then ""
                        else Text.Trim(Text.From([MATRÍCULA])),
                    NomeImovel =
                        if [IMÓVEL] = null then ""
                        else Text.Upper(Text.Trim(Text.From([IMÓVEL]))),
                    Municipio =
                        if [MUNICÍPIO] = null then ""
                        else Text.Upper(Text.Trim(Text.From([MUNICÍPIO]))),
                    Estado =
                        if [UF] = null then ""
                        else Text.Upper(Text.Trim(Text.From([UF])))
                in
                    if Codigo <> "" and Codigo <> "-" then
                        Codigo
                    else
                        Text.Combine({Matricula, NomeImovel, Municipio, Estado}, "|"),
            type text
        ),

    // Every column whose name starts with VALOR (includes VALOR 2027, 2028...)
    ColunasValores =
        List.Select(
            Table.ColumnNames(#"ID Imóvel Adicionado"),
            each Text.StartsWith(_, "VALOR ", Comparer.OrdinalIgnoreCase)
        ),

    #"Colunas Mantidas" =
        Table.SelectColumns(
            #"ID Imóvel Adicionado",
            {"ID_IMOVEL_CCIR"} & ColunasValores
        ),

    // Year columns become rows
    #"Anos Transformados em Linhas" =
        Table.Unpivot(
            #"Colunas Mantidas",
            ColunasValores,
            "COLUNA_ANO",
            "VALOR_BRUTO"
        ),

    // Removes the word VALOR and keeps only the year
    #"Ano Adicionado" =
        Table.AddColumn(
            #"Anos Transformados em Linhas",
            "Ano",
            each try Number.FromText(Text.Trim(Text.AfterDelimiter([COLUNA_ANO], "VALOR ")))
                 otherwise null,
            Int64.Type
        ),

    // Function that cleans and converts the payments
    LimparValor = (Valor as any) as nullable number =>
        let
            TextoOriginal =
                if Valor = null then null else Text.From(Valor, "en-US"),
            TextoSemMoeda =
                if TextoOriginal = null then null
                else Text.Replace(TextoOriginal, "R$", ""),
            TextoSemEspacos =
                if TextoSemMoeda = null then null
                else Text.Remove(
                    Text.Trim(Text.Clean(
                        Text.Replace(TextoSemMoeda, Character.FromNumber(160), "")
                    )),
                    {" "}
                ),
            TextoMaiusculo =
                if TextoSemEspacos = null then null else Text.Upper(TextoSemEspacos),
            Resultado =
                if TextoMaiusculo = null
                    or TextoMaiusculo = ""
                    or TextoMaiusculo = "-"
                    or TextoMaiusculo = "APROVADO"
                then null
                else if Value.Is(Valor, type number) then Number.From(Valor)
                else if Text.Contains(TextoSemEspacos, ",") then
                    try Number.FromText(TextoSemEspacos, "pt-BR") otherwise null
                else
                    try Number.FromText(TextoSemEspacos, "en-US") otherwise null
        in
            Resultado,

    // Cleans the value and ignores the ticket numbers typed in 2022
    // (fictitious numbers in this public version)
    #"Valor Pago Adicionado" =
        Table.AddColumn(
            #"Ano Adicionado",
            "VALOR_PAGO_CCIR",
            each
                if [Ano] = 2022
                    and List.Contains({900111, 900222, "900111", "900222"}, [VALOR_BRUTO])
                then null
                else LimparValor([VALOR_BRUTO]),
            type number
        ),

    // Drops column names that are not years
    #"Anos Válidos" =
        Table.SelectRows(#"Valor Pago Adicionado", each [Ano] <> null),

    // A date (Jan 1st) to allow a date-based calendar
    #"Data Ano Adicionada" =
        Table.AddColumn(#"Anos Válidos", "Data_Ano", each #date([Ano], 1, 1), type date),

    // Keeps numeric payments only. Zero stays; only null is removed.
    #"Pagamentos Válidos" =
        Table.SelectRows(#"Data Ano Adicionada", each [VALOR_PAGO_CCIR] <> null),

    #"Colunas Finais" =
        Table.SelectColumns(
            #"Pagamentos Válidos",
            {"ID_IMOVEL_CCIR", "Ano", "Data_Ano", "VALOR_PAGO_CCIR"}
        ),

    #"Tipos Finais" =
        Table.TransformColumnTypes(
            #"Colunas Finais",
            {
                {"ID_IMOVEL_CCIR", type text},
                {"Ano", Int64.Type},
                {"Data_Ano", type date},
                {"VALOR_PAGO_CCIR", type number}
            }
        )
in
    #"Tipos Finais"
