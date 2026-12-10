// =============================================================================
// DIM_IMOVEL_CCIR  ·  CCIR property dimension
// -----------------------------------------------------------------------------
// EN: Same ID_IMOVEL_CCIR key as the fact table. LimparArea converts the area
//     (number, pt-BR text or "-") and rounds it to 4 decimals. Table.Distinct
//     guarantees one row per key (required on the "1" side of the relationship).
// PT: Mesma chave da fato; limpeza da área; uma linha por imóvel.
// =============================================================================
let
    Fonte = BASE_CCIR_OFICIAL,

    #"Apenas Linhas de Imóveis" =
        Table.SelectRows(
            Fonte,
            each [IMÓVEL] <> null
                and Text.Trim(Text.From([IMÓVEL])) <> ""
        ),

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

    #"Colunas Mantidas" =
        Table.SelectColumns(
            #"ID Imóvel Adicionado",
            {
                "ID_IMOVEL_CCIR", "PROPRIETÁRIA REAL", "EMPRESA PAGADORA", "ESTAB",
                "IMÓVEL", "ÁREA (HA)", "MATRÍCULA", "CÓDIGO DO IMÓVEL RURAL",
                "MUNICÍPIO", "UF", "EMPRESA CADASTRADA", "CNPJ CADASTRO",
                "NATUREZA JURÍDICA"
            }
        ),

    // Function that fixes and rounds the area
    LimparArea = (Valor as any) as nullable number =>
        let
            Texto =
                if Valor = null then null
                else Text.Trim(Text.From(Valor, "en-US")),
            Resultado =
                if Texto = null or Texto = "" or Texto = "-" then null
                else if Value.Is(Valor, type number) then
                    Number.Round(Number.From(Valor), 4)
                else if Text.Contains(Texto, ",") then
                    try Number.Round(Number.FromText(Texto, "pt-BR"), 4) otherwise null
                else
                    try Number.Round(Number.FromText(Texto, "en-US"), 4) otherwise null
        in
            Resultado,

    #"Área Corrigida" =
        Table.TransformColumns(
            #"Colunas Mantidas",
            {{"ÁREA (HA)", LimparArea, type number}}
        ),

    #"Tipos Corrigidos" =
        Table.TransformColumnTypes(
            #"Área Corrigida",
            {
                {"ID_IMOVEL_CCIR", type text}, {"PROPRIETÁRIA REAL", type text},
                {"EMPRESA PAGADORA", type text}, {"ESTAB", type text},
                {"IMÓVEL", type text}, {"MATRÍCULA", type text},
                {"CÓDIGO DO IMÓVEL RURAL", type text}, {"MUNICÍPIO", type text},
                {"UF", type text}, {"EMPRESA CADASTRADA", type text},
                {"CNPJ CADASTRO", type text}, {"NATUREZA JURÍDICA", type text}
            }
        ),

    // Guarantees a single row per property in the dimension
    #"Imóveis Distintos" =
        Table.Distinct(#"Tipos Corrigidos", {"ID_IMOVEL_CCIR"})
in
    #"Imóveis Distintos"
